import QtQuick
import "../"

QtObject {
    id: root

    readonly property string defaultApiKey: "sXpGFDGZs0Dv1mmNFvYaGUvYwKX0PWIh"
    property int requestSeq: 0
    property var activeXhr: null
    property var cache: ({})
    property var cacheKeys: []

    function getApiKey() {
        try {
            if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
                let settings = Config.getSetting("launcher", {});
                if (settings && typeof settings.gifApiKey === "string" && settings.gifApiKey.trim() !== "") {
                    return settings.gifApiKey.trim();
                }
            }
        } catch (e) {}
        return defaultApiKey;
    }

    function normalizeKey(query) {
        let q = query ? String(query).trim() : "";
        return q === "" ? "__trending__" : q.toLowerCase();
    }

    function clearCacheKey(query) {
        let key = normalizeKey(query);
        if (cache[key] !== undefined) {
            let nextCache = Object.assign({}, cache);
            delete nextCache[key];
            cache = nextCache;
            cacheKeys = cacheKeys.filter(function(k) { return k !== key; });
        }
    }

    function abort() {
        if (activeXhr) {
            try {
                activeXhr.abort();
            } catch (e) {}
            activeXhr = null;
        }
    }

    function search(query, limit, callback) {
        let q = query ? String(query).trim() : "";
        let cacheKey = normalizeKey(q);

        if (cache[cacheKey] !== undefined) {
            if (callback) callback(cache[cacheKey], "");
            return;
        }

        abort();
        requestSeq += 1;
        let seq = requestSeq;
        let maxCount = (limit && limit > 0) ? limit : 30;
        let apiKey = getApiKey();

        let url = q === ""
            ? ("https://api.giphy.com/v1/gifs/trending?api_key=" + encodeURIComponent(apiKey) + "&limit=" + maxCount + "&rating=pg-13")
            : ("https://api.giphy.com/v1/gifs/search?api_key=" + encodeURIComponent(apiKey) + "&q=" + encodeURIComponent(q) + "&limit=" + maxCount + "&rating=pg-13");

        let xhr = new XMLHttpRequest();
        activeXhr = xhr;
        xhr.timeout = 10000;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (seq !== root.requestSeq) return;
            root.activeXhr = null;

            if (xhr.status === 200) {
                try {
                    let parsed = JSON.parse(xhr.responseText || "{}");
                    let list = Array.isArray(parsed.data) ? parsed.data : [];
                    let items = [];
                    for (let i = 0; i < list.length; i++) {
                        let item = list[i];
                        let imgs = item && item.images ? item.images : {};
                        let previewUrl = (imgs.fixed_width && imgs.fixed_width.url)
                            || (imgs.fixed_width_small && imgs.fixed_width_small.url)
                            || (imgs.original && imgs.original.url)
                            || "";
                        if (!previewUrl) continue;
                        let originalUrl = (imgs.original && imgs.original.url)
                            || (imgs.fixed_width && imgs.fixed_width.url)
                            || previewUrl;
                        items.push({
                            gifId: item.id || ("gif_" + i),
                            title: item.title || "GIF",
                            previewUrl: previewUrl,
                            originalUrl: originalUrl,
                            pageUrl: item.url || ""
                        });
                    }

                    let nextCache = Object.assign({}, root.cache);
                    let nextKeys = root.cacheKeys.filter(function(k) { return k !== cacheKey; });
                    nextKeys.push(cacheKey);
                    while (nextKeys.length > 20) {
                        let oldest = nextKeys.shift();
                        delete nextCache[oldest];
                    }
                    nextCache[cacheKey] = items;
                    root.cache = nextCache;
                    root.cacheKeys = nextKeys;

                    if (callback) callback(items, "");
                } catch (e) {
                    if (callback) callback([], "Failed to parse GIF response");
                }
            } else {
                let errMsg = xhr.status > 0
                    ? ("Failed to load GIFs (" + xhr.status + ")")
                    : "Network error loading GIFs";
                if (callback) callback([], errMsg);
            }
        };

        xhr.ontimeout = function() {
            if (seq !== root.requestSeq) return;
            root.activeXhr = null;
            if (callback) callback([], "Request timed out loading GIFs");
        };

        xhr.open("GET", url);
        xhr.send();
    }
}
