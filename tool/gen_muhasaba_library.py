# يولّد lib/features/muhasaba/domain/library_data.dart من جداول الملحق (المرجع: ملحق محاسبة النفس §٣).
import re, sys
src = sys.argv[1]
ids = """prayers_5 pray_mosque pray_first_row pray_takbeer pray_early rawatib witr duha qiyam khushu
quran_wird khatma_plan hifz_new hifz_review extra_page listen_quran tadabbur
adhkar_morning adhkar_evening adhkar_sleep adhkar_after_prayer istighfar_100 salawat_100 baqiyat adhkar_wake
fast_sunnah fast_mon_thu fast_white fast_occasions tongue_fast
sadaqa sadaqa_small feed_fasting feed_poor support_family spending_control
parents_birr parents_call silat_rahim visit_relative neighbor visit_sick
good_character truthful amana_work kazm_ghayz salam serve_people keep_promise
early_sleep less_phone wake_fajr day_plan main_task no_procrastinate tidy_space evening_review
exercise walk_7000 water sleep_7 healthy_food
lecture_attend book_read listen_lecture study_course memorize_hadith teach_someone
daily_dua khalwa dua_parents dua_accept_time istighfar_session
no_gheebah no_namima lower_gaze no_haram_content no_smoking no_cursing""".split()
groups = ['prayers']*10+['quran']*7+['dhikr']*8+['fasting']*5+['charity']*6+['kinship']*6+['character']*7+['time']*8+['health']*5+['knowledge']*6+['dua']*5+['avoid']*6
assert len(ids)==79==len(groups)
types = {'prayers_5':('count',5),'adhkar_after_prayer':('count',5),'istighfar_100':('count',100),'salawat_100':('count',100),
 'listen_quran':('duration',10),'exercise':('duration',20),'walk_7000':('count',7000),'water':('count',8),
 'study_course':('duration',60),'book_read':('count',10),'daily_dua':('duration',3),'khalwa':('duration',10),'istighfar_session':('duration',5),
 'sadaqa':('amount',1),'sadaqa_small':('amount',1),'spending_control':('amount',1)}
parents = {'pray_mosque':'prayers_5','pray_first_row':'prayers_5','pray_takbeer':'prayers_5','pray_early':'prayers_5','fast_mon_thu':'fast_sunnah','parents_call':'parents_birr'}
seasonal = {'fast_occasions':'occasions'}
days = {'fast_mon_thu':[1,4]}
white = {'fast_white'}
core = set('prayers_5 quran_wird adhkar_morning adhkar_evening adhkar_sleep fast_sunnah sadaqa parents_birr good_character early_sleep less_phone'.split())
rows = {}
for line in open(src, encoding='utf-8'):
    m = re.match(r'\|\s*(\d+)\s*\|(.+)\|\s*$', line)
    if not m: continue
    n = int(m.group(1)); cells = [c.strip() for c in m.group(2).split('|')]
    if len(cells) != 4 or not (1 <= n <= 79) or not cells[1].isdigit(): continue
    rows[n] = cells
assert len(rows)==79, len(rows)
def verify(t):
    if 'تقييم ذاتي' in t: return ('manual','selfRating')
    if 'مبلغ' in t: return ('manual','amount')
    if 'تلقائي + تأكيد' in t: return ('autoConfirm',None)
    if t.startswith('تلقائي') and 'الجهاز' not in t and 'الجزء' not in t: return ('auto',None)
    return ('manual',None)
def q(s): return "'" + s.replace("\\","\\\\").replace("'","\\'") + "'"
out = ["// مولَّد من ملحق محاسبة النفس (tool/gen_muhasaba_library.py) — لا تعدّله يدويًا.","import 'library.dart';","","const List<ItemSpec> kLibrary = ["]
for i,(id,g) in enumerate(zip(ids,groups), start=1):
    name, w, desc, ver = rows[i]
    v, t = verify(ver)
    ty, tg = types.get(id, ('yesNo',1))
    if t == 'selfRating': ty = 'selfRating'
    if id in types and types[id][0]=='amount': ty='amount'
    if id=='evening_review' or id in ('adhkar_morning','adhkar_evening','adhkar_sleep','khatma_plan','extra_page','less_phone'): v = 'auto' if id!='less_phone' else 'manual'
    sens = 'true' if g=='avoid' else 'false'
    par = q(parents[id]) if id in parents else 'null'
    sea = q(seasonal[id]) if id in seasonal else 'null'
    dy = ('[%s]' % ','.join(map(str,days[id]))) if id in days else 'null'
    wh = 'true' if id in white else 'false'
    out.append(f"  ItemSpec(id: {q(id)}, group: Group.{g}, name: {q(name)}, desc: {q(desc)}, weight: {w}, verify: Verify.{v}, type: ItemType.{ty}, target: {tg}, parent: {par}, sensitive: {sens}, isCore: {'true' if id in core else 'false'}, seasonal: {sea}, weekdays: {dy}, whiteDays: {wh}),")
out.append("];")
open('lib/features/muhasaba/domain/library_data.dart','w',encoding='utf-8').write(("\n".join(out)+"\n").translate(str.maketrans("٠١٢٣٤٥٦٧٨٩","0123456789")))
print('ok', len(rows))
