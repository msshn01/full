"""Sentetik eğitim verisi üretici (sahibi: İzzet).

KAYNAK BİLDİRİMİ (hackathon kuralı):
  Bu dosyadaki cümle çekirdekleri, ekler ve mahalle adları Claude (Anthropic) yardımıyla
  elle yazılmıştır. Gerçek vatandaş ihbarı içermez, kişisel veri yoktur.
  Uygun lisanslı, etiketli Türkçe belediye ihbar veri seti bulunamadığı için sentetik veri kullanıldı.

Çıktı: data/synthetic_train.csv  (text,category). İzzet'in topladığı data/train.csv ile birleştirilebilir.
Ayrı, elle yazılmış değerlendirme seti: data/eval.csv (şablonlardan BAĞIMSIZ cümleler).

Çalıştır (triage/ klasöründen):  python data/generate_synthetic.py
"""

from __future__ import annotations

import csv
import random
from pathlib import Path

ROOT = Path(__file__).resolve().parent
OUT = ROOT / "synthetic_train.csv"
PER_CATEGORY = 90
SEED = 42

NEIGHBORHOODS = [
    "Kavaklı", "Fatih", "Bahçelievler", "Yunus Emre", "Cumhuriyet", "Hürriyet", "Ergenekon",
    "Akyazı", "Karaağaç", "Halitpaşa", "Mimar Sinan", "Hacı Ali Efendi", "Atatürk", "İnönü",
]
STREETS = ["Fevzipaşa Caddesi", "Ordu Caddesi", "Hükümet Caddesi", "okulun önü", "camii yanı",
           "pazar yeri", "sağlık ocağının önü", "otogar civarı", "üniversite yolu", "çarşı içi"]

PREFIXES = [
    "", "", "", "{n} Mahallesi'nde ", "{n} mahallesinde ", "{s} ", "{n} Mahallesi {s}, ",
    "Merhaba, ", "Sayın yetkililer, ", "Acil bakılması lazım, ", "Mahallemizde ", "Sokağımızda ",
]
SUFFIXES = [
    "", "", "", ".", " lütfen ilgilenin.", " günlerdir böyle.", " bir haftadır kimse gelmedi.",
    " yardımcı olur musunuz?", " teşekkürler.", " biran önce çözülmesini rica ediyoruz.",
    " daha önce de bildirdik.", " çok mağduruz.",
]

CORES: dict[str, list[str]] = {
    # ---------------- Normal mod ----------------
    "ALTYAPI_YOL": [
        "yolda kocaman bir çukur var araçlar zarar görüyor",
        "asfalt tamamen bozulmuş her yer yama",
        "kaldırım taşları yerinden çıkmış yaşlılar düşüyor",
        "rögar kapağı yerinden oynamış tehlikeli duruyor",
        "kazı yapıldı ama yol kapatılmadı öylece bırakıldı",
        "yol çökmüş bir şerit kullanılamıyor",
        "parke taşları sökülmüş yürünmüyor",
        "kaldırımda engelli rampası kırık tekerlekli sandalye geçemiyor",
        "yağmurdan sonra yol göle dönüyor çünkü asfalt çökük",
        "köprünün korkuluğu kırılmış",
        "merdivenli yolun basamakları kırık",
        "yol çalışması aylardır bitmedi toz toprak içindeyiz",
        "rögar kapağı açık birisi düşecek",
        "asfaltta derin yarıklar oluştu",
        "kaldırım çok dar ve kırık bebek arabası geçmiyor",
    ],
    "AYDINLATMA": [
        "sokak lambası yanmıyor her yer zifiri karanlık",
        "parktaki aydınlatmalar akşamları hiç yanmıyor",
        "direkteki lamba sürekli yanıp sönüyor",
        "elektrik direği eğilmiş kablolar sarkıyor",
        "sokağımızda üç lamba birden arızalı",
        "gece yolda hiç ışık yok yürümeye korkuyoruz",
        "lambalar gündüz de yanık kalıyor enerji israfı",
        "alt geçidin aydınlatması çalışmıyor",
        "aydınlatma direğinin kapağı açık kablolar görünüyor",
        "okul yolundaki lambalar kırılmış",
        "köprü üstündeki ışıklar yanmıyor",
        "cadde lambaları akşam geç yanıyor sabah erken sönüyor",
    ],
    "SU_KANALIZASYON": [
        "ana su borusu patlamış sokak su içinde",
        "kanalizasyon taştı her yer pis su",
        "musluktan çamurlu su akıyor",
        "iki gündür sularımız kesik haber verilmedi",
        "rögardan pis koku geliyor kanalizasyon tıkalı",
        "su sayacının yanından sürekli su sızıyor",
        "yağmur suyu ızgarası tıkanmış su birikiyor",
        "bodrum katlara kanalizasyon suyu geri basıyor",
        "su basıncı çok düşük üst katlara su çıkmıyor",
        "çeşmeden gelen su kireçli ve kokulu",
        "yoldan sürekli su fışkırıyor boru kırık",
        "kanal ağzı açık kokudan durulmuyor",
    ],
    "COP_CEVRE": [
        "çöp konteyneri günlerdir boşaltılmadı taşıyor",
        "çöpler sokağa saçılmış köpekler dağıtıyor",
        "boş arsaya moloz ve çöp dökülüyor",
        "konteyner kırık kapağı kapanmıyor koku yayılıyor",
        "dere yatağına atık atılıyor",
        "çöp kamyonu bu hafta hiç gelmedi",
        "inşaat atıkları kaldırıma bırakılmış",
        "pazar yerinden sonra her yer çöp içinde kalıyor",
        "geri dönüşüm kutusu dolmuş kimse almıyor",
        "sokakta ölü hayvan var kaldırılması lazım",
        "biri eski koltuk ve eşyaları sokağa atmış",
        "konteynerlerin etrafı çok pis haşere üredi",
    ],
    "TRAFIK": [
        "trafik ışığı çalışmıyor kavşakta kaza olacak",
        "araçlar kaldırıma park ediyor yayalar yola iniyor",
        "okul önünde yaya geçidi yok çocuklar tehlikede",
        "kavşakta sinyalizasyon bozuk herkes birbirine giriyor",
        "trafik tabelası devrilmiş",
        "otobüs durağında araçlar park ediyor otobüs yanaşamıyor",
        "bu yolda araçlar çok hızlı gidiyor hız kesici lazım",
        "yaya geçidinin çizgileri silinmiş görünmüyor",
        "dönel kavşakta sürekli kaza oluyor",
        "belediye otobüsü saatinde gelmiyor",
        "çift sıra park yüzünden ambulans geçemedi",
        "yön levhası yanlış yeri gösteriyor",
    ],
    "PARK_BAHCE": [
        "parktaki salıncak kırılmış çocuklar yaralanabilir",
        "ağaç devrilmek üzere eğilmiş",
        "parktaki bankların hepsi kırık",
        "çimler aylardır biçilmedi",
        "oyun alanının zemini bozuk çocuklar düşüyor",
        "ağaç dalları elektrik tellerine değiyor budanması lazım",
        "parktaki çeşme çalışmıyor",
        "fırtınada kırılan ağaç dalları yolda duruyor",
        "yeşil alan sulanmıyor her şey kurudu",
        "parkın çitleri yıkılmış",
        "kaydırağın kenarı kırık keskin yeri var",
        "parktaki tuvaletler kilitli ve bakımsız",
    ],
    "GURULTU": [
        "gece yarısı yüksek sesle müzik çalınıyor uyuyamıyoruz",
        "inşaat sabah altıda başlıyor gürültüden durulmuyor",
        "üst kattaki işyeri gece boyunca ses yapıyor",
        "düğün salonundan gece ikiye kadar müzik geliyor",
        "egzozu patlak motosikletler gece tur atıyor",
        "kafenin hoparlörü sokağa taşıyor",
        "jeneratör sesi bütün gün devam ediyor",
        "eğlence mekanı saat sınırına uymuyor",
        "gece sokakta bağırış çağırış eksik olmuyor",
        "havai fişek atılıyor her gece",
        "fabrikadan sürekli uğultu geliyor",
    ],
    "GUVENLIK": [
        "sokakta şüpheli kişiler dolaşıyor arabaları kurcalıyorlar",
        "parkta her akşam kavga çıkıyor",
        "metruk binaya girip çıkan kişiler var tehlikeli",
        "başıboş köpek sürüsü çocuklara saldırıyor",
        "dükkanların camlarını kırıp hırsızlık yaptılar",
        "okul çevresinde madde satıldığından şüpheleniyoruz",
        "kaçak yapı inşaat devam ediyor",
        "boş binada yangın çıkarabilecek şekilde ateş yakıyorlar",
        "gece araçların lastiklerini kesiyorlar",
        "dilenci çocuklar kavşakta araçlara yaklaşıyor tehlikeli",
    ],
    "CEVRE_DUZENI": [
        "seyyar satıcılar kaldırımı işgal etmiş",
        "izinsiz tabela kaldırıma dikilmiş",
        "kafe masalarını yaya yoluna koymuş",
        "dükkan ürünlerini kaldırıma diziyor",
        "terk edilmiş hurda araç sokakta duruyor",
        "izinsiz afişler her yere asılmış",
        "esnaf duba koyup yolu kapatmış",
        "kaldırımda kaçak büfe kurulmuş",
        "inşaat malzemesi kaldırıma yığılmış",
        "manav kasaları yüzünden kaldırımdan geçilmiyor",
        "ayaklı reklam panosu yaya yolunu kapatıyor",
        "pazarcılar izinsiz tezgah açmış",
    ],
    "KAR_BUZLANMA": [
        "sokağımıza hiç kar küreme aracı gelmedi",
        "kaldırımlar buz tuttu insanlar düşüyor",
        "yokuş buzlanmış araçlar çıkamıyor",
        "yola tuz atılmamış her yer kaygan",
        "kar yüzünden mahalle yolu kapandı",
        "çatılardan sarkan buz sarkıtları tehlike yaratıyor",
        "otobüs durağının etrafı buz pisti gibi",
        "kar küreyen araç karı kapımızın önüne yığdı",
        "okul yolu buz tuttu çocuklar kayıp düşüyor",
        "köy yolu karla kapandı dışarı çıkamıyoruz",
        "merdivenler buzla kaplı tuzlama yapılmadı",
        "kar birikintisi yüzünden ana caddeye çıkış yok",
    ],
    "SOSYAL_YARDIM": [
        "yalnız yaşayan yaşlı komşumuzun market alışverişine yardım lazım",
        "engelli vatandaş için tekerlekli sandalye ihtiyacı var",
        "ihtiyaç sahibi bir aile kışlık yakacak bekliyor",
        "yatalak hastamız için evde bakım desteği istiyoruz",
        "maddi durumu kötü aileye gıda kolisi talep ediyoruz",
        "yaşlı teyzemizin kapısının önündeki karı kürüyecek kimse yok",
        "öğrenci kardeşimiz için burs ve kırtasiye desteği",
        "evsiz bir vatandaş soğukta parkta yatıyor",
        "yaşlı amcanın hastaneye gidişi için araç desteği lazım",
        "çocuklu dul kadına destek olunmasını istiyoruz",
        "engelli kişinin evine rampa yapılması gerekiyor",
        "muhtaç aileye bebek maması ve bez yardımı",
    ],
    "DIGER": [
        "belediyenin çalışma saatlerini öğrenmek istiyorum",
        "nikah salonu randevusu nasıl alınır",
        "emlak vergisi borcumu nereden sorgularım",
        "mahallemize kütüphane açılmasını öneriyorum",
        "belediye çalışanları çok ilgiliydi teşekkür ederim",
        "cenaze hizmetleri için kimi aramalıyım",
        "kültür merkezinde hangi kurslar var",
        "belediye web sitesi açılmıyor",
        "yeni park yapılması önerim var",
        "su faturamda bir hata olduğunu düşünüyorum",
        "imar durumu belgesi nasıl alınır",
        "belediyenin konser takvimi ne zaman açıklanacak",
    ],
    # ---------------- Kriz modu ----------------
    "ENKAZ": [
        "bina çöktü enkaz altında insanlar var",
        "enkazdan ses geliyor mahsur kalan var",
        "apartmanın yarısı yıkıldı içeride aile var",
        "göçük altında kalan komşumuza ulaşamıyoruz",
        "enkaz altından yardım çağıran sesler duyuyoruz",
        "üç katlı bina tamamen yıkıldı",
        "duvar çöktü altında birileri olabilir",
        "binanın merdiven boşluğu çöktü insanlar mahsur",
        "yıkılan evin altında yaşlı bir kadın kaldı",
        "enkaz kaldırmak için iş makinesi lazım",
        "çökmüş binadan telefonla mesaj attılar yaşıyorlar",
        "okul binası hasar aldı içeride kimse kaldı mı bilmiyoruz",
    ],
    "YARALI": [
        "ağır yaralı var kanaması durmuyor",
        "bacağı kırılmış biri yürüyemiyor",
        "yaşlı adam bilincini kaybetti",
        "çocuk başından yaralandı acil ambulans",
        "nefes almakta zorlanan yaralı var",
        "enkazdan çıkarılan kişi yaralı müdahale gerekiyor",
        "birçok yaralı var ilk yardım lazım",
        "kolunda derin kesik var kan kaybediyor",
        "düşen cam parçaları yüzünden yaralananlar var",
        "hamile kadın yaralandı hastaneye ulaşamıyoruz",
        "kalp krizi geçiren biri var acil doktor",
        "yanık yarası olan çocuk var",
    ],
    "SU_GIDA": [
        "toplanma alanında içme suyu bitti",
        "iki gündür yemek gelmedi çocuklar aç",
        "bebek maması lazım",
        "susuz kaldık içecek su yok",
        "çadırkentte gıda dağıtımı yapılmadı",
        "yaşlılar için yumuşak gıda ihtiyacı var",
        "temiz su yok çeşmelerden bulanık su akıyor",
        "elli kişilik grup için erzak lazım",
        "sıcak yemek dağıtımı bize ulaşmadı",
        "hasta çocuk için su ve gıda gerekli",
        "ekmek ve su kuyruğu çok uzun yetmiyor",
        "aç kalan aileler var yardım bekliyoruz",
    ],
    "BARINMA": [
        "evimiz hasarlı dışarıda kalıyoruz çadır lazım",
        "gece çok soğuk battaniye ihtiyacı var",
        "çadır su aldı başka çadır gerekiyor",
        "bebekli aile açıkta kaldı barınacak yer yok",
        "toplanma alanında çadır yetmiyor",
        "soba ve ısıtıcı ihtiyacı var donuyoruz",
        "evimize giremiyoruz kalacak yer arıyoruz",
        "yaşlı annem soğukta arabada yatıyor",
        "konteyner kent başvurusu nasıl yapılır",
        "uyku tulumu ve mont lazım",
        "barınma alanında elektrik yok ısınamıyoruz",
        "evsiz kalan on kişilik aileye çadır",
    ],
    "ILAC_SAGLIK": [
        "şeker hastası için insülin lazım",
        "tansiyon ilacım evde kaldı alamıyorum",
        "diyaliz hastası tedaviye ulaşamıyor",
        "astım hastası çocuğun ilacı bitti",
        "kronik hasta için düzenli ilaç gerekiyor",
        "toplanma alanında doktor yok hasta var",
        "epilepsi ilacı bitti nöbet riski var",
        "yaşlı babamın kalp ilaçları lazım",
        "ateşi çok yüksek çocuk için doktor gerekiyor",
        "oksijen tüpü bitmek üzere",
        "hamile kadın kontrol için sağlık personeli istiyor",
        "psikolojik destek ihtiyacı olan çocuklar var",
    ],
    "YANGIN": [
        "binadan duman yükseliyor yangın var",
        "alevler komşu eve sıçradı",
        "deprem sonrası elektrik kontağından yangın çıktı",
        "çadırda yangın çıktı",
        "dükkan yanıyor içeride kimse var mı bilmiyoruz",
        "çatıdan alev çıkıyor itfaiye lazım",
        "ormanlık alanda yangın başladı",
        "araç yanıyor yanında binalar var",
        "bodrum kattan yoğun duman geliyor",
        "soba devrildi ev yanıyor",
        "trafo patladı alev aldı",
        "yanan binada mahsur kalanlar var",
    ],
    "GAZ_KACAGI": [
        "binada yoğun doğalgaz kokusu var",
        "gaz borusu kırılmış ıslık sesi geliyor",
        "sokakta gaz kokusu yayılıyor",
        "hasarlı binada doğalgaz vanası kapatılamadı",
        "tüp gaz kaçırıyor",
        "doğalgaz kutusu deprem sonrası hasar gördü",
        "apartman merdivenlerinde ağır gaz kokusu",
        "gaz sızıntısı var elektrik açmaya korkuyoruz",
        "yıkılan evin altından gaz kokusu geliyor",
        "doğalgaz hattı yerden fışkırıyor",
        "mutfaktan gaz kokusu geliyor başımız dönüyor",
        "kombi patladı gaz kaçağı olabilir",
    ],
}

TR_ASCII = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")


def noisify(text: str, rng: random.Random) -> str:
    """Gerçek kullanıcı yazımına benzetmek için hafif gürültü."""
    r = rng.random()
    if r < 0.15:
        text = text.translate(TR_ASCII)  # Türkçe karakter kullanmayanlar
    elif r < 0.25:
        text = text.upper()  # büyük harfle yazanlar
    if rng.random() < 0.3:
        text = text[0].upper() + text[1:]
    return text


def make_sentence(core: str, rng: random.Random) -> str:
    prefix = rng.choice(PREFIXES).format(n=rng.choice(NEIGHBORHOODS), s=rng.choice(STREETS))
    suffix = rng.choice(SUFFIXES)
    return noisify(f"{prefix}{core}{suffix}".strip(), rng)


def main() -> None:
    rng = random.Random(SEED)
    rows: list[tuple[str, str]] = []
    for category, cores in CORES.items():
        seen: set[str] = set(cores)
        rows.extend((c, category) for c in cores)  # her çekirdek en az bir kez, sade haliyle
        attempts = 0
        while len(seen) < PER_CATEGORY and attempts < PER_CATEGORY * 20:
            attempts += 1
            s = make_sentence(rng.choice(cores), rng)
            if s not in seen:
                seen.add(s)
                rows.append((s, category))
    rng.shuffle(rows)
    with OUT.open("w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["text", "category"])
        w.writerows(rows)
    print(f"{len(rows)} satır yazıldı -> {OUT} ({len(CORES)} kategori)")


if __name__ == "__main__":
    main()
