(function() {
    'use strict';

    if (window.__kcanotifyHookInstalled) {
        return;
    }
    window.__kcanotifyHookInstalled = true;

    const BRIDGE_NAME = 'kcsapiBridge';
    const TARGET_PATH_KEYWORD = '/kcsapi/';

    function isTargetUrl(url) {
        if (!url || typeof url !== 'string') return false;
        return url.indexOf(TARGET_PATH_KEYWORD) !== -1;
    }

    function normalizeUrl(rawUrl) {
        try {
            return new URL(rawUrl, window.location.href).href;
        } catch (e) {
            return String(rawUrl);
        }
    }

    function serializeBody(body) {
        if (body == null) return '';
        if (typeof body === 'string') return body;
        if (body instanceof URLSearchParams) return body.toString();
        if (body instanceof FormData) {
            const pairs = [];
            body.forEach((value, key) => {
                pairs.push(encodeURIComponent(key) + '=' + encodeURIComponent(String(value)));
            });
            return pairs.join('&');
        }
        if (body instanceof ArrayBuffer || ArrayBuffer.isView(body)) {
            try {
                return new TextDecoder('utf-8').decode(body);
            } catch (e) {
                return '[BinaryData]';
            }
        }
        return String(body);
    }

    function postToNative(payload) {
        try {
            if (window.webkit &&
                window.webkit.messageHandlers &&
                window.webkit.messageHandlers[BRIDGE_NAME]) {
                window.webkit.messageHandlers[BRIDGE_NAME].postMessage(payload);
            }
        } catch (err) {}
    }

    if (typeof window.fetch === 'function') {
        const originalFetch = window.fetch;
        window.fetch = async function(input, init) {
            const rawUrl = (input instanceof Request) ? input.url : String(input);
            const fullUrl = normalizeUrl(rawUrl);
            const method = (init && init.method) || (input instanceof Request && input.method) || 'GET';

            let requestBody = '';
            if (init && init.body !== undefined) {
                requestBody = serializeBody(init.body);
            } else if (input instanceof Request && input.body !== null) {
                try {
                    const clonedReq = input.clone();
                    requestBody = await clonedReq.text();
                } catch (e) {
                    requestBody = '';
                }
            }

            const response = await originalFetch.apply(this, arguments);

            if (isTargetUrl(fullUrl)) {
                try {
                    const clonedRes = response.clone();
                    clonedRes.text().then(function(responseText) {
                        postToNative({
                            url: fullUrl,
                            method: method.toUpperCase(),
                            requestBody: requestBody,
                            responseText: responseText,
                            timestamp: Date.now()
                        });
                    }).catch(function() {});
                } catch (e) {}
            }

            return response;
        };
    }

    const originalXHROpen = XMLHttpRequest.prototype.open;
    const originalXHRSend = XMLHttpRequest.prototype.send;

    XMLHttpRequest.prototype.open = function(method, url) {
        this.__kcMethod = method ? String(method).toUpperCase() : 'GET';
        this.__kcUrl = normalizeUrl(url);
        return originalXHROpen.apply(this, arguments);
    };

    XMLHttpRequest.prototype.send = function(body) {
        if (this.__kcUrl && isTargetUrl(this.__kcUrl)) {
            const capturedUrl = this.__kcUrl;
            const capturedMethod = this.__kcMethod || 'POST';
            const capturedReqBody = serializeBody(body);

            this.addEventListener('load', function() {
                try {
                    let responseText = '';
                    if (this.responseType === '' || this.responseType === 'text') {
                        responseText = this.responseText;
                    } else if (this.responseType === 'arraybuffer' && this.response) {
                        responseText = new TextDecoder('utf-8').decode(this.response);
                    }

                    if (responseText) {
                        postToNative({
                            url: capturedUrl,
                            method: capturedMethod,
                            requestBody: capturedReqBody,
                            responseText: responseText,
                            timestamp: Date.now()
                        });
                    }
                } catch (e) {}
            }, { once: true });
        }

        return originalXHRSend.apply(this, arguments);
    };
})();
