package com.azkar.azkar

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/** نص المصحف وفهرس صفحاته من assets (نفس ملفات Flutter) لعرض الورد داخل الشاشة الإجبارية. */
object QData {
    val NAMES = arrayOf("الفاتحة", "البقرة", "آل عمران", "النساء", "المائدة", "الأنعام", "الأعراف", "الأنفال", "التوبة", "يونس", "هود", "يوسف", "الرعد", "إبراهيم", "الحجر", "النحل", "الإسراء", "الكهف", "مريم", "طه", "الأنبياء", "الحج", "المؤمنون", "النور", "الفرقان", "الشعراء", "النمل", "القصص", "العنكبوت", "الروم", "لقمان", "السجدة", "الأحزاب", "سبأ", "فاطر", "يس", "الصافات", "ص", "الزمر", "غافر", "فصلت", "الشورى", "الزخرف", "الدخان", "الجاثية", "الأحقاف", "محمد", "الفتح", "الحجرات", "ق", "الذاريات", "الطور", "النجم", "القمر", "الرحمن", "الواقعة", "الحديد", "المجادلة", "الحشر", "الممتحنة", "الصف", "الجمعة", "المنافقون", "التغابن", "الطلاق", "التحريم", "الملك", "القلم", "الحاقة", "المعارج", "نوح", "الجن", "المزمل", "المدثر", "القيامة", "الإنسان", "المرسلات", "النبأ", "النازعات", "عبس", "التكوير", "الانفطار", "المطففين", "الانشقاق", "البروج", "الطارق", "الأعلى", "الغاشية", "الفجر", "البلد", "الشمس", "الليل", "الضحى", "الشرح", "التين", "العلق", "القدر", "البينة", "الزلزلة", "العاديات", "القارعة", "التكاثر", "العصر", "الهمزة", "الفيل", "قريش", "الماعون", "الكوثر", "الكافرون", "النصر", "المسد", "الإخلاص", "الفلق", "الناس")
    private var q: JSONObject? = null
    private var pages: JSONArray? = null

    private fun read(c: Context, f: String) =
        c.assets.open("flutter_assets/assets/$f").bufferedReader(Charsets.UTF_8).use { it.readText() }

    @Synchronized
    fun load(c: Context): Boolean {
        if (q != null && pages != null) return true
        return try {
            q = JSONObject(read(c, "quran.json"))
            pages = JSONArray(read(c, "pages.json"))
            pages!!.length() == 604 && q!!.length() == 114
        } catch (_: Exception) { false }
    }

    fun text(s: Int, a: Int): String = q!!.getJSONArray(s.toString()).optString(a - 1, "")
    private fun count(s: Int) = q!!.getJSONArray(s.toString()).length()
    fun start(p: Int): IntArray {
        val x = pages!!.getJSONArray(p.coerceIn(1, 604) - 1)
        return intArrayOf(x.getInt(0), x.getInt(1), x.getInt(2))
    }
    fun juz(p: Int) = start(p)[2]

    /** آيات الصفحة (سورة، آية). */
    fun ayahs(p: Int): List<Pair<Int, Int>> {
        val a = start(p)
        val e = if (p >= 604) intArrayOf(115, 1) else start(p + 1)
        val out = ArrayList<Pair<Int, Int>>()
        var s = a[0]; var n = a[1]
        while (s < e[0] || (s == e[0] && n < e[1])) {
            out.add(s to n)
            n++
            if (n > count(s)) { s++; n = 1 }
            if (s > 114) break
        }
        return out
    }
}
