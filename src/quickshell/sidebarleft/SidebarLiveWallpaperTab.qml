import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    property string provider: "motionbgs"
    property string initialProvider: "motionbgs"
    property bool liveMode: true
    property bool nsfwMode: false
    property string sortMode: "toplist"
    property string query: ""
    property int currentPage: 1
    property bool appendMode: false
    property var seenKeys: ({})
    property bool loading: false
    property string statusMsg: ""
    property var downloadedIds: ({})
    property var previewItem: null

    readonly property var providers: [
        { id: "all",      label: "All" },
        { id: "anime",    label: "Anime" },
        { id: "dark",     label: "Dark" },
        { id: "nature",   label: "Nature" },
        { id: "fantasy",  label: "Fantasy" },
        { id: "space",    label: "Space" },
        { id: "konachan", label: "Konachan" },
        { id: "yandere",  label: "Yande.re" }
    ]

    // One shared player for all grid hover previews. A MediaPlayer per cell
    // reserves an audio/video pipeline each — this keeps RAM flat.
    MediaPlayer {
        id: hoverPlayerGlobal
        audioOutput: AudioOutput { muted: true }
        loops: MediaPlayer.Infinite
    }

    ListModel {
        id: wpModel
    }

    Timer {
        id: searchDebounce
        interval: 420
        repeat: false
        onTriggered: {
            if (root.query !== whIn.text) {
                root.query = whIn.text;
                root.search(1, false);
            }
        }
    }

    function wpDir() {
        return Config.getSetting("wallpaperDir", "")
            || Config.getSetting("wallpaper_dir", "")
            || Quickshell.env("WALLPAPER_DIR")
            || (Quickshell.env("HOME") + "/Pictures/Wallpapers");
    }

    function wcraftOrder() {
        if (sortMode === "hot") return "downloads";
        if (sortMode === "date_added") return "date";
        return "ratings";
    }

    function cleanBooruTags(rawQuery) {
        let s = String(rawQuery || "").toLowerCase().trim();
        if (s === "") return [];
        let ignore = { "anime": true, "wallpaper": true, "wallpapers": true, "4k": true, "hd": true, "1080p": true, "background": true };
        let remap = { "girl": "1girl", "girls": "multiple_girls", "dark": "night", "nature": "landscape", "city": "cityscape" };
        let words = s.split(/[\s,]+/).filter(Boolean).filter(w => !ignore[w]);
        if (words.length === 0) return [];
        if (words.length === 2 && words[1].length <= 3 && /^\d+$/.test(words[1])) {
            return [words[0] + "-" + words[1]];
        }
        if (words.length === 2 && !remap[words[0]] && !remap[words[1]]) {
            return [words[0] + "_" + words[1]];
        }
        let out = [];
        for (let i = 0; i < words.length; i++) {
            let w = words[i];
            out.push(remap[w] || w);
        }
        return out;
    }

    // Universal All-Web 1080p/4K Wallpaper Search
    function buildAllWebSearchUrl(searchTerms, pageNum) {
        let q = String(searchTerms || "").trim();
        if (q === "") q = "4k desktop wallpaper";
        else if (q.toLowerCase().indexOf("wallpaper") === -1) q += " 4k wallpaper";
        if (sortMode === "date_added") q += " latest";
        let pg = (sortMode === "random") ? (Math.floor(Math.random() * 12) + 1) : Math.max(1, pageNum || 1);
        let first = (pg - 1) * 35 + 1;
        let adlt = nsfwMode ? "off" : "strict";
        return "https://www.bing.com/images/async?q=" + encodeURIComponent(q)
            + "&first=" + first
            + "&count=35"
            + "&adlt=" + adlt
            + "&qft=+filterui:imagesize-wallpaper+filterui:aspect-wide";
    }

    function buildWcraftUrl(cat, pageNum, ignoreQuery) {
        let q = ignoreQuery ? "" : query.trim();
        let ord = wcraftOrder();
        let pg = (sortMode === "random") ? (Math.floor(Math.random() * 100) + 1) : Math.max(1, pageNum || 1);
        if (q !== "") {
            if (q.toLowerCase() === "anime" && (!cat || cat === "all" || cat === "anime")) {
                return "https://wallpaperscraft.com/catalog/anime/" + ord + "/1920x1080/page" + pg;
            }
            return "https://wallpaperscraft.com/search/?order=" + ord + "&page=" + pg + "&query=" + encodeURIComponent(q) + "&size=1920x1080";
        }
        if (!cat || cat === "all") {
            return "https://wallpaperscraft.com/all/" + ord + "/1920x1080/page" + pg;
        }
        return "https://wallpaperscraft.com/catalog/" + cat + "/" + ord + "/1920x1080/page" + pg;
    }

    function buildSingleUrl(prov, pageNum, limitCount, forceNsfw) {
        let lim = limitCount || 24;
        let pg = Math.max(1, pageNum || 1);

        if (prov === "motionbgs") {
            let base = "https://motionbgs.com";
            let q = String(query || "").trim();
            let page = (sortMode === "random") ? (Math.floor(Math.random() * 40) + 1) : pg;
            if (q !== "") {
                return base + "/search?q=" + encodeURIComponent(q) + (page > 1 ? ("&page=" + page) : "");
            }
            return base + (page > 1 ? ("/" + page + "/") : "/");
        }

        if (prov === "anime" || prov === "dark" || prov === "nature" || prov === "fantasy" || prov === "space" || prov === "wcraft") {
            let cat = (prov === "wcraft") ? "all" : prov;
            return buildWcraftUrl(cat, pg, false);
        }

        if (prov === "konachan" || prov === "yandere") {
            let base = (prov === "yandere") ? "https://yande.re/post.json" : "https://konachan.net/post.json";
            let tags = cleanBooruTags(query);
            // Enforce >= 1920x1080 (1080p and above only)
            tags.push("width:1920..");
            tags.push("height:1080..");
            if (sortMode === "toplist" || sortMode === "hot") tags.push("order:score");
            else if (sortMode === "random") tags.push("order:random");

            if (prov === "konachan") {
                tags.push("rating:safe");
            } else {
                tags.push((forceNsfw || nsfwMode) ? "rating:explicit" : "rating:safe");
            }
            let tagStr = encodeURIComponent(tags.join(" "));
            return base + "?limit=" + lim + "&page=" + pg + (tagStr ? ("&tags=" + tagStr) : "");
        }

        return "";
    }

    function decodeHtmlAttr(s) {
        return String(s || "")
            .replace(/&quot;/g, "\"")
            .replace(/&amp;/g, "&")
            .replace(/&#39;/g, "'")
            .replace(/&lt;/g, "<")
            .replace(/&gt;/g, ">");
    }

    function isWatermarkedHost(urlStr) {
        let u = String(urlStr || "").toLowerCase();
        return u.indexOf("shutterstock.") !== -1
            || u.indexOf("istockphoto.") !== -1
            || u.indexOf("gettyimages.") !== -1
            || u.indexOf("alamy.") !== -1
            || u.indexOf("123rf.") !== -1
            || u.indexOf("dreamstime.") !== -1
            || u.indexOf("depositphotos.") !== -1
            || u.indexOf("vecteezy.") !== -1
            || u.indexOf("freepik.") !== -1;
    }

    function parseAllWebHtml(htmlText) {
        let raw = htmlText || "";
        let re = /m="(\{[^"]+\})"[^>]*href="([^"]*)"/g;
        let match = null;
        let out = [];
        let localSeen = {};
        while ((match = re.exec(raw)) !== null) {
            try {
                let jsonStr = decodeHtmlAttr(match[1]);
                let hrefStr = decodeHtmlAttr(match[2]);
                let meta = JSON.parse(jsonStr);
                let murl = String(meta.murl || "");
                let turl = String(meta.turl || "");
                let purl = String(meta.purl || murl);
                let cid  = String(meta.cid || meta.md5 || out.length).replace(/[^a-zA-Z0-9_-]/g, "");
                if (!murl || isWatermarkedHost(murl) || isWatermarkedHost(purl)) continue;
                if (localSeen[cid]) continue;

                let wMatch = /expw=(\d+)/.exec(hrefStr);
                let hMatch = /exph=(\d+)/.exec(hrefStr);
                let w = wMatch ? Number(wMatch[1]) : 0;
                let h = hMatch ? Number(hMatch[1]) : 0;
                // Strictly keep ONLY 1080p (1920x1080) and above widescreen wallpapers
                if (w < 1920 || h < 1080 || w < h) continue;

                localSeen[cid] = true;
                let resStr = w + "x" + h;
                let crispThumb = turl ? (turl + "&w=640&h=360&c=7&rs=1&qlt=92") : murl;
                let hdFallback = turl ? (turl + "&w=1920&h=1080&qlt=100") : murl;

                out.push({
                    key: "web-" + cid,
                    id: cid,
                    source: "web",
                    thumb: murl,
                    smallThumb: crispThumb,
                    path: murl,
                    fallbackPath: hdFallback,
                    url: purl || murl,
                    res: resStr,
                    sizeKb: 0
                });
            } catch (e) {}
        }
        return out;
    }

    function parseWcraftHtml(prov, htmlText) {
        let raw = htmlText || "";
        let re = /https:\/\/images\.wallpaperscraft\.com\/image\/single\/([a-zA-Z0-9_]+)_300x168\.jpg/g;
        let match = null;
        let out = [];
        let localSeen = {};
        while ((match = re.exec(raw)) !== null) {
            let slug = match[1];
            if (!slug || localSeen[slug]) continue;
            localSeen[slug] = true;
            // Use 1280x720 HD for crisp preview/thumbnails, and 3840x2160 (4K) / 1920x1080 (1080p) for download
            let hdThumb  = "https://images.wallpaperscraft.com/image/single/" + slug + "_1280x720.jpg";
            let fhdUrl   = "https://images.wallpaperscraft.com/image/single/" + slug + "_1920x1080.jpg";
            let uhd4kUrl = "https://images.wallpaperscraft.com/image/single/" + slug + "_3840x2160.jpg";
            let pageUrl  = "https://wallpaperscraft.com/wallpaper/" + slug;
            out.push({
                key: "wcraft-" + slug,
                id: slug,
                source: prov,
                thumb: fhdUrl,
                smallThumb: hdThumb,
                path: uhd4kUrl,
                fallbackPath: fhdUrl,
                url: pageUrl,
                res: "1920x1080",
                sizeKb: 0
            });
        }
        return out;
    }

    // motionbgs.com — 4K animated wallpapers (anime, games, nature...)
    function parseMotionBgsHtml(rawText) {
        let raw = rawText || "";
        let out = [];
        let localSeen = {};
        let re = /<a\s+title="([^"]*)"\s+href="?([^" >]+)"?[^>]*>([\s\S]*?)<\/a>/g;
        let m = null;
        while ((m = re.exec(raw)) !== null) {
            let block = m[3] || "";
            let im = /src="([^"]*\/media\/[^"]+\.(?:jpg|jpeg|webp))"/i.exec(block)
                  || /src=(\/i\/c\/[^ >]+\.(?:jpg|jpeg|webp))/i.exec(block);
            if (!im) continue;

            let imgUrl = decodeHtmlAttr(im[1]);
            if (imgUrl.indexOf("//") === 0) imgUrl = "https:" + imgUrl;
            else if (imgUrl.charAt(0) === "/") imgUrl = "https://motionbgs.com" + imgUrl;

            let idm = /\/media\/(\d+)\//.exec(imgUrl);
            let id = idm ? idm[1] : String(out.length + 1);
            if (localSeen[id]) continue;
            localSeen[id] = true;

            let pageUrl = decodeHtmlAttr(m[2] || "");
            if (pageUrl.charAt(0) === "/") pageUrl = "https://motionbgs.com" + pageUrl;

            // /i/c/364x205/media/... -> /media/... (original 4K jpg)
            let full = imgUrl.replace(/\/i\/c\/\d+x\d+\//, "/").replace(/\.webp$/i, ".jpg");
            let thumb = imgUrl.replace(/\/i\/c\/\d+x\d+\//, "/i/c/960x540/").replace(/\.webp$/i, ".jpg");
            // motionbgs: lightweight 960p for hover/preview, real 4K/HD for download
            let videoPreview = full.replace(/\.(?:3840x2160|1920x1080)?\.?jpg$/i, ".960x540.mp4");
            let video = "https://motionbgs.com/dl/4k/" + id;
            let videoFallback = "https://motionbgs.com/dl/hd/" + id;
            let title = decodeHtmlAttr(m[1] || "");
            if (title === "") {
                let tm = /class=ttl>([^<]+)</.exec(block);
                title = tm ? decodeHtmlAttr(tm[1]) : ("Live wallpaper " + id);
            }

            out.push({
                key: "motionbgs-" + id,
                id: id,
                source: "motionbgs",
                thumb: full,
                smallThumb: thumb,
                path: full,
                fallbackPath: thumb,
                video: video,
                videoFallback: videoFallback,
                videoPreview: videoPreview,
                url: pageUrl || "https://motionbgs.com",
                res: full.indexOf("3840x2160") !== -1 ? "3840x2160" : "1920x1080",
                sizeKb: 0
            });
        }
        return out;
    }

    function parseProviderItems(prov, rawText) {
        let raw = (rawText || "").trim();
        if (raw === "") return [];

        if (prov === "motionbgs") return parseMotionBgsHtml(raw);

        if (prov === "web") {
            return parseAllWebHtml(raw);
        }

        if (prov === "anime" || prov === "dark" || prov === "nature" || prov === "fantasy" || prov === "space" || prov === "wcraft") {
            return parseWcraftHtml(prov, raw);
        }

        if (raw.indexOf("<html") !== -1 || raw.indexOf("<!DOCTYPE") !== -1) return [];

        let obj = null;
        try {
            obj = JSON.parse(raw);
        } catch (e) {
            return [];
        }

        if (prov === "konachan" || prov === "yandere") {
            if (!Array.isArray(obj)) return [];
            let host = (prov === "yandere") ? "https://yande.re" : "https://konachan.net";
            return obj.filter(w => {
                if (!w || !(w.file_url || w.jpeg_url)) return false;
                let width = Number(w.width) || 0;
                let height = Number(w.height) || 0;
                // Strictly >= 1920x1080 widescreen only
                return (width >= 1920 && height >= 1080 && width >= height);
            }).map(w => {
                let idStr = String(w.id || "");
                let fullOrig = w.file_url || w.jpeg_url || w.sample_url || "";
                let sampleHd = w.sample_url || w.jpeg_url || fullOrig;
                return {
                    key: prov + "-" + idStr,
                    id: idStr,
                    source: prov,
                    thumb: sampleHd,
                    smallThumb: sampleHd,
                    path: fullOrig,
                    fallbackPath: sampleHd,
                    url: host + "/post/show/" + idStr,
                    res: w.width + "x" + w.height,
                    sizeKb: w.file_size ? Math.round(w.file_size / 1024) : 0
                };
            });
        }

        return [];
    }

    function appendUniqueItems(newItems) {
        let seen = Object.assign({}, root.seenKeys);
        if (!root.appendMode) {
            wpModel.clear();
            seen = ({});
        }
        let added = 0;
        for (let i = 0; i < newItems.length; i++) {
            let it = newItems[i];
            if (!it || !it.key) continue;
            if (seen[it.key]) continue;
            seen[it.key] = true;
            wpModel.append({
                key: String(it.key || ""),
                id: String(it.id || ""),
                source: String(it.source || ""),
                thumb: String(it.thumb || ""),
                smallThumb: String(it.smallThumb || ""),
                path: String(it.path || ""),
                fallbackPath: String(it.fallbackPath || ""),
                video: String(it.video || ""),
                videoFallback: String(it.videoFallback || ""),
                videoPreview: String(it.videoPreview || ""),
                url: String(it.url || ""),
                res: String(it.res || ""),
                sizeKb: Number(it.sizeKb || 0)
            });
            added++;
        }
        root.seenKeys = seen;
        return added;
    }

    function search(page, isAppend) {
        if (whProc.running) whProc.running = false;
        currentPage = page || 1;
        appendMode = !!isAppend;
        if (!appendMode) {
            seenKeys = ({});
            wpModel.clear();
        }
        loading = true;
        statusMsg = "";

        // MotionBGS: dedicated browser (search query or 4K live wallpaper feed)
        if (provider === "motionbgs") {
            let u = buildSingleUrl("motionbgs", currentPage, 24, false);
            whProc.command = [
                "curl", "-sSL", "--compressed", "--max-time", "12",
                "-A", "Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0",
                u
            ];
            whProc.running = true;
            return;
        }

        let q = query.trim();
        let qLower = q.toLowerCase();

        // 1. Any search query: search across all wallpaper websites (>=1920x1080) + WallpapersCraft + Konachan + Yande.re
        if (q !== "") {
            let webQuery = q;
            if (provider !== "all" && provider !== "konachan" && provider !== "yandere" && qLower.indexOf(provider) === -1) {
                webQuery = q + " " + provider;
            }
            let uWeb = buildAllWebSearchUrl(webQuery, currentPage);
            let uWc  = buildWcraftUrl(provider === "all" ? "all" : provider, currentPage, false);
            let uKon = buildSingleUrl("konachan", currentPage, 18, false);
            let uYan = buildSingleUrl("yandere",  currentPage, 18, nsfwMode);

            whProc.command = [
                "sh", "-c",
                "d=$(mktemp -d); " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0' \"$1\" >\"$d/1\" 2>/dev/null & " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0' \"$2\" >\"$d/2\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$3\" >\"$d/3\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$4\" >\"$d/4\" 2>/dev/null & " +
                "wait; " +
                "cat \"$d/1\" 2>/dev/null; printf '\\n___SEARCH_SPLIT___\\n'; " +
                "cat \"$d/2\" 2>/dev/null; printf '\\n___SEARCH_SPLIT___\\n'; " +
                "cat \"$d/3\" 2>/dev/null; printf '\\n___SEARCH_SPLIT___\\n'; " +
                "cat \"$d/4\" 2>/dev/null; " +
                "rm -rf \"$d\"",
                "sh", uWeb, uWc, uKon, uYan
            ];
            whProc.running = true;
            return;
        }

        // 2. Anime tab without query: WallpapersCraft Anime (2 pages) + Konachan (>=1080p) + Yande.re (>=1080p)
        if (provider === "anime") {
            let pg1 = (currentPage - 1) * 2 + 1;
            let pg2 = (currentPage - 1) * 2 + 2;
            let uWc1 = buildWcraftUrl("anime", pg1, true);
            let uWc2 = buildWcraftUrl("anime", pg2, true);
            let uKon = buildSingleUrl("konachan", currentPage, 20, false);
            let uYan = buildSingleUrl("yandere",  currentPage, 20, nsfwMode);

            whProc.command = [
                "sh", "-c",
                "d=$(mktemp -d); " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$1\" >\"$d/1\" 2>/dev/null & " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$2\" >\"$d/2\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$3\" >\"$d/3\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$4\" >\"$d/4\" 2>/dev/null & " +
                "wait; " +
                "cat \"$d/1\" 2>/dev/null; printf '\\n___ANIME_SPLIT___\\n'; " +
                "cat \"$d/2\" 2>/dev/null; printf '\\n___ANIME_SPLIT___\\n'; " +
                "cat \"$d/3\" 2>/dev/null; printf '\\n___ANIME_SPLIT___\\n'; " +
                "cat \"$d/4\" 2>/dev/null; " +
                "rm -rf \"$d\"",
                "sh", uWc1, uWc2, uKon, uYan
            ];
            whProc.running = true;
            return;
        }

        // 3. "All" mode without search query: mix Normal (Top, Dark, Nature) + Anime (WallpapersCraft Anime & Konachan >=1080p) + 18+ (>=1080p) if enabled
        if (provider === "all") {
            let uTop     = buildWcraftUrl("all",     currentPage, true);
            let uDark    = buildWcraftUrl("dark",    currentPage, true);
            let uNature  = buildWcraftUrl("nature",  currentPage, true);
            let uWcAnime = buildWcraftUrl("anime",   currentPage, true);
            let uKon     = buildSingleUrl("konachan", currentPage, 14, false);
            let uNsfw    = nsfwMode ? buildSingleUrl("yandere", currentPage, 10, true) : "";

            whProc.command = [
                "sh", "-c",
                "d=$(mktemp -d); " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$1\" >\"$d/1\" 2>/dev/null & " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$2\" >\"$d/2\" 2>/dev/null & " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$3\" >\"$d/3\" 2>/dev/null & " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$4\" >\"$d/4\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$5\" >\"$d/5\" 2>/dev/null & " +
                "if [ -n \"$6\" ]; then curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$6\" >\"$d/6\" 2>/dev/null & fi; " +
                "wait; " +
                "cat \"$d/1\" 2>/dev/null; printf '\\n___PART_SPLIT___\\n'; " +
                "cat \"$d/2\" 2>/dev/null; printf '\\n___PART_SPLIT___\\n'; " +
                "cat \"$d/3\" 2>/dev/null; printf '\\n___PART_SPLIT___\\n'; " +
                "cat \"$d/4\" 2>/dev/null; printf '\\n___PART_SPLIT___\\n'; " +
                "cat \"$d/5\" 2>/dev/null; printf '\\n___PART_SPLIT___\\n'; " +
                "cat \"$d/6\" 2>/dev/null; " +
                "rm -rf \"$d\"",
                "sh", uTop, uDark, uNature, uWcAnime, uKon, uNsfw
            ];
            whProc.running = true;
            return;
        }

        // 4. Individual website/category mode
        if (!nsfwMode) {
            let url = buildSingleUrl(provider, currentPage, 24, false);
            whProc.command = [
                "curl", "-sSL", "--compressed", "--max-time", "12",
                "-A", "Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0",
                url
            ];
            whProc.running = true;
        } else {
            let safeUrl = buildSingleUrl(provider, currentPage, 18, false);
            let nsfwUrl = buildSingleUrl("yandere", currentPage, 10, true);
            whProc.command = [
                "sh", "-c",
                "s=$(mktemp); n=$(mktemp); " +
                "curl -sSL --compressed --max-time 10 -A 'Mozilla/5.0' \"$1\" >\"$s\" 2>/dev/null & " +
                "curl -sSL --max-time 10 -A 'Serpantinum/1.0' \"$2\" >\"$n\" 2>/dev/null & " +
                "wait; " +
                "cat \"$s\"; printf '\\n___NSFW_SPLIT___\\n'; cat \"$n\"; " +
                "rm -f \"$s\" \"$n\"",
                "sh", safeUrl, nsfwUrl
            ];
            whProc.running = true;
        }
    }

    function loadMore() {
        if (loading || whProc.running) return;
        search(currentPage + 1, true);
    }

    // Download the real live wallpaper at the best available resolution:
    // 4K mp4 -> HD 1080p mp4 -> 960p preview mp4 -> HD still image.
    function downloadWallpaper(wp, applyAfter) {
        if (!wp) return;
        let dir = wpDir();
        let prefix = (wp.source || root.provider) + "-";
        let base = prefix + wp.id;
        let isLive = !!(wp.video && wp.video !== "");
        let vurls = isLive ? [wp.video, wp.videoFallback, wp.videoPreview].filter(u => u && u !== "") : [];
        let imgPrimary = wp.path || "";
        let imgFallback = wp.fallbackPath || wp.thumb || wp.path || "";
        let ref = wp.url || wp.path || "";
        if (imgPrimary === "" && vurls.length === 0) return;

        statusMsg = (applyAfter ? "Applying " : "Downloading ") + (isLive ? "4K live " : "HD ") + base + "...";
        dlProc.running = false;
        dlProc.destPath = "";
        dlProc.wpId = wp.id;
        dlProc.applyAfter = !!applyAfter;
        dlProc.command = [
            "sh", "-c",
            "mkdir -p \"$1\"; " +
            "destv=\"$1/$2.mp4\"; desti=\"$1/$2.jpg\"; " +
            "if [ -s \"$destv\" ] && [ $(stat -c%s \"$destv\" 2>/dev/null || echo 0) -gt 45000 ]; then echo \"$destv\"; exit 0; fi; " +
            "if [ -s \"$desti\" ] && [ $(stat -c%s \"$desti\" 2>/dev/null || echo 0) -gt 45000 ]; then echo \"$desti\"; exit 0; fi; " +
            "tmp=\"$1/$2.tmp\"; rm -f \"$tmp\"; " +
            "ua='Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0'; " +
            "fetch() { curl -fsSL -A \"$ua\" -e \"$5\" --max-time 90 -o \"$tmp\" \"$1\" 2>/dev/null; }; " +
            "if [ \"$6\" = \"1\" ]; then " +
            "  for vu in \"$7\" \"$8\" \"$9\"; do " +
            "    [ -n \"$vu\" ] || continue; " +
            "    fetch \"$vu\"; " +
            "    if [ -s \"$tmp\" ] && [ $(stat -c%s \"$tmp\" 2>/dev/null || echo 0) -gt 45000 ] && file -b --mime-type \"$tmp\" | grep -q '^video/'; then " +
            "      mv -f \"$tmp\" \"$destv\"; echo \"$destv\"; exit 0; " +
            "    fi; " +
            "    rm -f \"$tmp\"; " +
            "  done; " +
            "fi; " +
            "fetch \"$3\"; " +
            "if [ -s \"$tmp\" ] && [ $(stat -c%s \"$tmp\" 2>/dev/null || echo 0) -gt 45000 ] && file -b --mime-type \"$tmp\" | grep -q '^image/'; then " +
            "  mv -f \"$tmp\" \"$desti\"; echo \"$desti\"; exit 0; " +
            "fi; " +
            "rm -f \"$tmp\"; " +
            "fetch \"$4\"; " +
            "if [ -s \"$tmp\" ] && [ $(stat -c%s \"$tmp\" 2>/dev/null || echo 0) -gt 45000 ] && file -b --mime-type \"$tmp\" | grep -q '^image/'; then " +
            "  mv -f \"$tmp\" \"$desti\"; echo \"$desti\"; exit 0; " +
            "fi; " +
            "rm -f \"$tmp\"; exit 1",
            "sh", dir, base, imgPrimary, imgFallback, ref,
            (isLive ? "1" : "0"), (vurls[0] || ""), (vurls[1] || ""), (vurls[2] || "")
        ];
        dlProc.running = true;
    }

    Process {
        id: whProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                let raw = (text || "").trim();
                try {
                    if (raw.indexOf("___SEARCH_SPLIT___") !== -1) {
                        let chunks = raw.split("___SEARCH_SPLIT___");
                        let cWeb = root.parseProviderItems("web",      chunks[0] || "");
                        let cWc  = root.parseProviderItems("wcraft",   chunks[1] || "");
                        let cKon = root.parseProviderItems("konachan", chunks[2] || "");
                        let cYan = root.parseProviderItems("yandere",  chunks[3] || "");

                        let combined = [];
                        if (root.provider === "konachan") {
                            combined = [].concat(cKon).concat(cYan).concat(cWc).concat(cWeb);
                        } else if (root.provider === "yandere") {
                            combined = [].concat(cYan).concat(cKon).concat(cWc).concat(cWeb);
                        } else if (root.provider === "anime") {
                            combined = [].concat(cWc).concat(cKon).concat(cYan).concat(cWeb);
                        } else {
                            combined = [].concat(cWc).concat(cWeb).concat(cKon).concat(cYan);
                        }
                        root.appendUniqueItems(combined);
                        return;
                    }

                    if (raw.indexOf("___ANIME_SPLIT___") !== -1) {
                        let chunks = raw.split("___ANIME_SPLIT___");
                        let cWc1 = root.parseProviderItems("anime",    chunks[0] || "");
                        let cWc2 = root.parseProviderItems("anime",    chunks[1] || "");
                        let cKon = root.parseProviderItems("konachan", chunks[2] || "");
                        let cYan = root.parseProviderItems("yandere",  chunks[3] || "");
                        let combined = [].concat(cWc1).concat(cKon).concat(cWc2).concat(cYan);
                        root.appendUniqueItems(combined);
                        return;
                    }

                    if (raw.indexOf("___PART_SPLIT___") !== -1) {
                        let chunks = raw.split("___PART_SPLIT___");
                        let cTop     = root.parseProviderItems("wcraft",   chunks[0] || "");
                        let cDark    = root.parseProviderItems("dark",     chunks[1] || "");
                        let cNature  = root.parseProviderItems("nature",   chunks[2] || "");
                        let cWcAnime = root.parseProviderItems("anime",    chunks[3] || "");
                        let cKon     = root.parseProviderItems("konachan", chunks[4] || "");
                        let cNsfw    = root.nsfwMode ? root.parseProviderItems("yandere", chunks[5] || "") : [];

                        let combined = []
                            .concat(cTop.slice(0, 8))
                            .concat(cDark.slice(0, 6))
                            .concat(cNature.slice(0, 6))
                            .concat(cWcAnime.slice(0, 6))
                            .concat(cKon.slice(0, 6))
                            .concat(cNsfw.slice(0, 6));
                        root.appendUniqueItems(combined);
                        return;
                    }

                    if (raw.indexOf("___NSFW_SPLIT___") !== -1) {
                        let parts = raw.split("___NSFW_SPLIT___");
                        let safeItems = root.parseProviderItems(root.provider, parts[0] || "");
                        let nsfwItems = root.parseProviderItems("yandere", parts[1] || "");
                        let combined = safeItems.concat(nsfwItems.slice(0, 6));
                        root.appendUniqueItems(combined);
                        return;
                    }

                    let items = root.parseProviderItems(root.provider, raw);
                    root.appendUniqueItems(items);
                    return;
                } catch (e) {}
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.loading = false;
        }
    }

    Process {
        id: dlProc
        property string destPath: ""
        property string wpId: ""
        property bool applyAfter: false
        stdout: StdioCollector {
            id: dlOut
            onStreamFinished: {
                let p = (text || "").trim().split("\n").pop().trim();
                if (p !== "") dlProc.destPath = p;
            }
        }
        onExited: code => {
            let finalPath = destPath || ((dlOut.text || "").trim().split("\n").pop().trim());
            let isVid = finalPath.toLowerCase().endsWith(".mp4");
            if (code === 0 && finalPath !== "") {
                let d = Object.assign({}, root.downloadedIds);
                d[wpId] = finalPath;
                root.downloadedIds = d;
                let fname = finalPath.split("/").pop();
                let title = applyAfter
                    ? (isVid ? "Live wallpaper applied" : "Wallpaper applied")
                    : (isVid ? "Live wallpaper downloaded" : "Wallpaper downloaded");
                let msg = fname + (isVid ? " · 4K/HD MP4" : " · HD image");
                if (applyAfter) {
                    root.statusMsg = "Applied " + fname + "!";
                    if (typeof Wallpaper !== "undefined") Wallpaper.setWallpaper("all", finalPath, "fade");
                } else {
                    root.statusMsg = "Saved to " + finalPath;
                }
                Quickshell.execDetached([
                    "serpantinum-core", "notify",
                    "--app", "Wallpapers", "--urgency", "normal", "--",
                    title, msg
                ]);
            } else {
                root.statusMsg = "Download failed.";
                Quickshell.execDetached([
                    "serpantinum-core", "notify",
                    "--app", "Wallpapers", "--urgency", "critical", "--",
                    "Download failed", "Could not save " + wpId
                ]);
            }
        }
    }

    Component.onCompleted: {
        if (liveMode || initialProvider !== "") provider = initialProvider || "motionbgs";
        search(1, false);
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(7)

        // Search input + clear button + folder open
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(34)
                radius: root.s(10)
                color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
                border.width: 1
                border.color: whIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

                TextInput {
                    id: whIn
                    anchors.fill: parent
                    anchors.leftMargin: root.s(10)
                    anchors.rightMargin: root.s(26)
                    verticalAlignment: TextInput.AlignVCenter
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    clip: true
                    onTextEdited: searchDebounce.restart()
                    onAccepted: {
                        searchDebounce.stop();
                        root.query = text;
                        root.search(1, false);
                    }

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: parent.text === ""
                        text: root.liveMode
                            ? "󰍉  Search 4K live wallpapers (anime, games, nature)..."
                            : "󰍉  Search 1080p/4K wallpapers (su 57, anime, dark)..."
                        color: ThemeBackend.overlay0
                        font: parent.font
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: root.s(8)
                    anchors.verticalCenter: parent.verticalCenter
                    visible: whIn.text !== ""
                    text: "✕"
                    font.pixelSize: root.s(12)
                    color: ThemeBackend.subtext0
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            searchDebounce.stop();
                            whIn.text = "";
                            root.query = "";
                            root.search(1, false);
                        }
                    }
                }
            }

            Rectangle {
                width: root.s(34); height: root.s(34); radius: root.s(10)
                color: dirMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
                Text { anchors.centerIn: parent; text: "󰉋"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(15); color: ThemeBackend.subtext1 }
                MouseArea {
                    id: dirMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["xdg-open", root.wpDir()])
                }
            }
        }

        // Popular tags — one clean row, scrollable left/right (Live WP only)
        ListView {
            visible: root.liveMode
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(28)
            orientation: ListView.Horizontal
            flickableDirection: Flickable.HorizontalFlick
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            spacing: root.s(6)
            model: [
                "anime", "demonslayer", "car", "goku", "naruto", "bmw", "onepiece", "nature",
                "pokemon", "minecraft", "samurai", "rain", "spiderman", "white", "batman", "space",
                "red", "dark", "bleach", "cyberpunk", "valorant", "cat", "blue", "purple"
            ]
            delegate: Rectangle {
                required property string modelData
                readonly property bool active: root.query.toLowerCase() === modelData
                width: tagTxt.implicitWidth + root.s(18)
                height: root.s(26)
                radius: root.s(8)
                color: active ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)
                Text {
                    id: tagTxt
                    anchors.centerIn: parent
                    text: modelData
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: active ? ThemeBackend.crust : ThemeBackend.subtext1
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        searchDebounce.stop();
                        whIn.text = modelData;
                        root.query = modelData;
                        root.search(1, false);
                    }
                }
            }
        }

        // Website / Category selector pills
        GridLayout {
            visible: !root.liveMode
            Layout.fillWidth: true
            columns: 4
            rowSpacing: root.s(4)
            columnSpacing: root.s(4)

            Repeater {
                model: root.providers
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool act: root.provider === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(24)
                    radius: root.s(7)
                    color: act ? ThemeBackend.blue : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        font.weight: act ? Font.Bold : Font.Normal
                        color: act ? ThemeBackend.crust : ThemeBackend.subtext1
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.provider !== modelData.id) {
                                root.provider = modelData.id;
                                root.search(1, false);
                            }
                        }
                    }
                }
            }
        }

        // Sort + 18+ toggle on the side
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(4)
            Repeater {
                model: [
                    { id: "toplist",    label: "Top" },
                    { id: "hot",        label: "Hot" },
                    { id: "date_added", label: "Latest" },
                    { id: "random",     label: "Random" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool act: root.sortMode === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(24)
                    radius: root.s(7)
                    color: act ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        font.weight: act ? Font.Bold : Font.Normal
                        color: act ? ThemeBackend.crust : ThemeBackend.subtext1
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.sortMode = modelData.id; root.search(1, false); }
                    }
                }
            }

            // 18+ toggle pill on the side
            Rectangle {
                visible: !root.liveMode
                implicitWidth: nsfwTxt.implicitWidth + root.s(12)
                Layout.preferredHeight: root.s(24)
                radius: root.s(7)
                color: root.nsfwMode ? ThemeBackend.red : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                Text {
                    id: nsfwTxt
                    anchors.centerIn: parent
                    text: "18+"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.weight: root.nsfwMode ? Font.Bold : Font.Normal
                    color: root.nsfwMode ? ThemeBackend.crust : ThemeBackend.subtext1
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.nsfwMode = !root.nsfwMode;
                        root.search(1, false);
                    }
                }
            }
        }

        // Status line
        Text {
            visible: root.statusMsg !== ""
            text: root.statusMsg
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(10)
            color: ThemeBackend.green
            elide: Text.ElideMiddle
            Layout.fillWidth: true
        }

        // Grid of wallpapers with persistent ListModel, visible ScrollBar, and seamless infinite scroll
        GridView {
            id: wpGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            cellWidth: Math.floor((width - root.s(8)) / 2)
            cellHeight: Math.floor(cellWidth * 0.62)
            model: wpModel
            cacheBuffer: cellHeight * 6

            function checkAutoLoadMore() {
                if (root.loading || whProc.running || wpModel.count === 0) return;
                if (contentHeight > height && (contentY + height >= contentHeight - cellHeight * 2.5)) {
                    root.loadMore();
                } else if (atYEnd) {
                    root.loadMore();
                }
            }

            onContentYChanged: checkAutoLoadMore()
            onAtYEndChanged: if (atYEnd) checkAutoLoadMore()

            footer: Item {
                width: wpGrid.width
                height: root.loading && wpModel.count > 0 ? root.s(36) : root.s(8)
                Text {
                    anchors.centerIn: parent
                    visible: root.loading && wpModel.count > 0
                    text: "Loading more wallpapers..."
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    color: ThemeBackend.subtext0
                }
            }

            ScrollBar.vertical: ScrollBar {
                id: vbar
                policy: ScrollBar.AlwaysOn
                width: root.s(6)
                anchors.right: parent.right
                contentItem: Rectangle {
                    implicitWidth: root.s(6)
                    radius: root.s(3)
                    color: vbar.pressed ? ThemeBackend.mauve : (vbar.hovered ? ThemeBackend.subtext0 : Qt.rgba(1, 1, 1, 0.28))
                }
                background: Rectangle {
                    implicitWidth: root.s(6)
                    radius: root.s(3)
                    color: Qt.rgba(0, 0, 0, 0.2)
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.loading && wpModel.count === 0
                text: "Loading wallpapers..."
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                color: ThemeBackend.subtext0
            }

            delegate: Item {
                id: cellItem
                required property string id
                required property string source
                required property string thumb
                required property string smallThumb
                required property string path
                required property string fallbackPath
                required property string video
                required property string videoFallback
                required property string videoPreview
                required property string url
                required property string res
                required property int sizeKb

                readonly property bool isSaved: !!root.downloadedIds[cellItem.id]
                readonly property var itemObj: ({
                    id: cellItem.id,
                    source: cellItem.source,
                    thumb: cellItem.thumb,
                    smallThumb: cellItem.smallThumb,
                    path: cellItem.path,
                    fallbackPath: cellItem.fallbackPath,
                    video: cellItem.video,
                    videoFallback: cellItem.videoFallback,
                    videoPreview: cellItem.videoPreview,
                    url: cellItem.url,
                    res: cellItem.res,
                    sizeKb: cellItem.sizeKb
                })

                width: wpGrid.cellWidth
                height: wpGrid.cellHeight

                Rectangle {
                    id: cardRect
                    anchors.fill: parent
                    anchors.margins: root.s(4)
                    radius: root.s(8)
                    color: ThemeBackend.surface0
                    clip: true
                    border.width: cellHover.containsMouse ? 2 : 1
                    border.color: cellHover.containsMouse ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

                    Image {
                        z: 0
                        anchors.fill: parent
                        source: cellItem.smallThumb || cellItem.thumb
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        mipmap: true
                        smooth: true
                        cache: false   // don't hold decoded thumbnails in RAM
                    }

                    // Hover preview uses ONE shared player (see hoverPlayerGlobal)
                    VideoOutput {
                        id: hoverVideo
                        anchors.fill: parent
                        z: 1
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: cellItem.video !== "" && cellHover.containsMouse
                                 && hoverPlayerGlobal.playbackState === MediaPlayer.PlayingState
                                 && hoverPlayerGlobal.videoOutput === hoverVideo
                    }

                    // Click image to open Preview Lightbox
                    MouseArea {
                        id: cellHover
                        z: 3
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.previewItem = cellItem.itemObj
                        onContainsMouseChanged: {
                            if (containsMouse && cellItem.video !== "") {
                                hoverPlayerGlobal.videoOutput = hoverVideo;
                                hoverPlayerGlobal.source = cellItem.videoPreview || cellItem.video;
                                hoverPlayerGlobal.play();
                            } else {
                                hoverPlayerGlobal.stop();
                                hoverPlayerGlobal.source = "";
                                hoverPlayerGlobal.videoOutput = null;
                            }
                        }
                    }

                    // Resolution badge (top-left)
                    Rectangle {
                        z: 4
                        visible: cellItem.res !== ""
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: root.s(4)
                        implicitWidth: resTxt.implicitWidth + root.s(8)
                        implicitHeight: root.s(16)
                        radius: root.s(4)
                        color: Qt.rgba(0, 0, 0, 0.65)
                        Text { id: resTxt; anchors.centerIn: parent; text: cellItem.res; font.pixelSize: root.s(9); color: "#ffffff" }
                    }

                    // Bottom quick action bar (Download / Set Wallpaper / Open Browser)
                    Rectangle {
                        z: 4
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: root.s(28)
                        color: Qt.rgba(0, 0, 0, 0.72)
                        visible: cellHover.containsMouse || cellItem.isSaved || dlBtnMa.containsMouse || setBtnMa.containsMouse || webBtnMa.containsMouse

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(6)
                            anchors.rightMargin: root.s(6)
                            spacing: root.s(4)

                            // Download only
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: root.s(20)
                                radius: root.s(5)
                                color: cellItem.isSaved ? ThemeBackend.green : (dlBtnMa.containsMouse ? ThemeBackend.blue : Qt.rgba(1, 1, 1, 0.16))
                                Text {
                                    anchors.centerIn: parent
                                    text: cellItem.isSaved ? "󰄬 Saved" : "󰇚 Save"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9)
                                    font.weight: Font.DemiBold
                                    color: (cellItem.isSaved || dlBtnMa.containsMouse) ? ThemeBackend.crust : "#ffffff"
                                }
                                MouseArea {
                                    id: dlBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.downloadWallpaper(cellItem.itemObj, false)
                                }
                            }

                            // Set as wallpaper
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: root.s(20)
                                radius: root.s(5)
                                color: setBtnMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.16)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰸉 Set"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9)
                                    font.weight: Font.DemiBold
                                    color: setBtnMa.containsMouse ? ThemeBackend.crust : "#ffffff"
                                }
                                MouseArea {
                                    id: setBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.downloadWallpaper(cellItem.itemObj, true)
                                }
                            }

                            // Open in browser
                            Rectangle {
                                width: root.s(22); height: root.s(20); radius: root.s(5)
                                color: webBtnMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(1, 1, 1, 0.14)
                                Text { anchors.centerIn: parent; text: "󰏌"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: "#ffffff" }
                                MouseArea {
                                    id: webBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached(["xdg-open", cellItem.url])
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Full Preview Lightbox Overlay (click any wallpaper) ──
    Rectangle {
        anchors.fill: parent
        visible: root.previewItem !== null
        radius: root.s(12)
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.96)
        z: 50

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(10)
            spacing: root.s(10)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: root.previewItem ? ((root.previewItem.source || root.provider) + "-" + root.previewItem.id + "  ·  " + root.previewItem.res + (root.previewItem.sizeKb ? ("  ·  " + root.previewItem.sizeKb + " KB") : "")) : ""
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    color: ThemeBackend.subtext1
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Rectangle {
                    visible: previewFrame.hasVideo
                    width: root.s(26); height: root.s(26); radius: root.s(13)
                    color: ThemeBackend.surface1
                    Text {
                        anchors.centerIn: parent
                        text: previewPlayer.playbackState === MediaPlayer.PlayingState ? "󰊃" : "󰊚"
                        font.pixelSize: root.s(12)
                        color: ThemeBackend.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (previewPlayer.playbackState === MediaPlayer.PlayingState) previewPlayer.pause();
                            else previewPlayer.play();
                        }
                    }
                }

                Rectangle {
                    width: root.s(26); height: root.s(26); radius: root.s(13)
                    color: ThemeBackend.surface1
                    Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: root.s(12); color: ThemeBackend.text }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            previewPlayer.stop();
                            root.previewItem = null;
                        }
                    }
                }
            }

            Rectangle {
                id: previewFrame
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: root.s(10)
                color: "#000000"
                clip: true

                readonly property bool hasVideo: !!(root.previewItem && root.previewItem.video !== "")

                // Full preview plays the motion wallpaper as a looping video.
                MediaPlayer {
                    id: previewPlayer
                    audioOutput: AudioOutput { muted: true }
                    videoOutput: previewVideo
                    loops: MediaPlayer.Infinite
                    source: previewFrame.hasVideo ? (root.previewItem.videoPreview || root.previewItem.video) : ""
                    onSourceChanged: if (source !== "") play()
                }

                VideoOutput {
                    id: previewVideo
                    anchors.fill: parent
                    z: 1
                    fillMode: VideoOutput.PreserveAspectFit
                    visible: previewPlayer.playbackState === MediaPlayer.PlayingState
                }

                Image {
                    id: previewImg
                    z: 0
                    anchors.fill: parent
                    visible: !previewFrame.hasVideo || previewPlayer.playbackState !== MediaPlayer.PlayingState
                    source: root.previewItem ? (root.previewItem.thumb || root.previewItem.path) : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    mipmap: true
                    smooth: true
                    onStatusChanged: {
                        if (status === Image.Error && root.previewItem && root.previewItem.fallbackPath && source != root.previewItem.fallbackPath) {
                            source = root.previewItem.fallbackPath;
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(6)

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: root.s(34)
                    cornerRadius: root.s(9)
                    buttonIcon: "󰇚"
                    buttonText: "Download"
                    textFontSize: root.s(11)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: { if (root.previewItem) root.downloadWallpaper(root.previewItem, false); }
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: root.s(34)
                    cornerRadius: root.s(9)
                    buttonIcon: "󰸉"
                    buttonText: "Set Wallpaper"
                    textFontSize: root.s(11)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onClicked: { if (root.previewItem) root.downloadWallpaper(root.previewItem, true); }
                }

                ClickButton {
                    implicitHeight: root.s(34)
                    horizontalPadding: root.s(10)
                    cornerRadius: root.s(9)
                    buttonIcon: "󰏌"
                    buttonText: ""
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    onClicked: { if (root.previewItem) Quickshell.execDetached(["xdg-open", root.previewItem.url]); }
                }
            }
        }
    }
}
