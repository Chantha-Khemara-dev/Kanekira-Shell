import QtQuick
import "./EmojiData.js" as EmojiData

QtObject {
    function search(query, limit, category) {
        return EmojiData.search(query, limit, category);
    }
}
