"""What is new in this version, for each language of the App Store page."""
WN = {
    'ar-SA': 'الجديد في هذا التحديث:\n• الإعدادات أرتب وأقل أزرارًا: كل شيء في خمسة صفوف واضحة.\n• صفحة الحساب مرتبة من جديد، وفي آخرها الخروج ومسح البيانات وحذف الحساب.\n• «اكتب كما تتكلم» يفهم الأسماء أحسن: الاسم الناقص أو المكتوب بترتيب آخر، وإن اشتبه سألك «هل تقصد؟».\n• إصلاحات وتحسينات في الثبات.',
    'en-US': "What's new:\n• Tidier settings with fewer rows: everything in five clear groups.\n• A reorganised account page, with sign out, erase data and delete account together at the end.\n• «Write as you speak» understands names better: shortened names or names in another order, and it asks «Did you mean?» when unsure.\n• Fixes and stability improvements.",
    'ur': 'اس اپ ڈیٹ میں نیا:\n• ترتیبات زیادہ صاف اور کم بٹنوں کے ساتھ۔\n• اکاؤنٹ کا صفحہ نئے سرے سے مرتب۔\n• «جیسے بولیں ویسے لکھیں» نام بہتر سمجھتا ہے۔\n• اصلاحات اور بہتریاں۔',
    'hi': 'इस अपडेट में नया:\n• सेटिंग्स ज़्यादा साफ़ और कम पंक्तियों में: सब कुछ पाँच स्पष्ट समूहों में।\n• खाता पेज नए सिरे से व्यवस्थित; साइन आउट, डेटा मिटाना और खाता हटाना अंत में एक साथ।\n• «जैसा बोलें वैसा लिखें» नाम बेहतर समझता है: अधूरे या अलग क्रम में लिखे नाम, और संदेह हो तो «क्या आपका मतलब…?» पूछता है।\n• सुधार और स्थिरता।',
    'bn-BD': 'এই আপডেটে নতুন:\n• সেটিংস আরও গোছানো ও কম সারিতে: সবকিছু পাঁচটি স্পষ্ট ভাগে।\n• অ্যাকাউন্ট পাতা নতুন করে সাজানো; সাইন আউট, ডেটা মোছা ও অ্যাকাউন্ট মুছে ফেলা শেষে একসাথে।\n• «যেমন বলেন তেমন লিখুন» নাম আরও ভালো বোঝে: অসম্পূর্ণ বা অন্য ক্রমে লেখা নাম, আর সন্দেহ হলে «আপনি কি বোঝাচ্ছেন…?» জিজ্ঞাসা করে।\n• সংশোধন ও স্থিতিশীলতা।',
    'zh-Hans': '本次更新：\n• 设置更整洁、行数更少：所有内容归为五个清晰的分组。\n• 重新整理的账户页面，退出、清除数据和删除账户集中在末尾。\n• “怎么说就怎么写”更懂人名：简写或顺序不同的名字也能识别，不确定时会问“您是指…？”。\n• 修复与稳定性改进。',
    'tr': 'Bu güncellemede yeni:\n• Daha düzenli ve daha az satırlı ayarlar: her şey beş net grupta.\n• Yeniden düzenlenen hesap sayfası; çıkış, verileri silme ve hesabı silme sonda bir arada.\n• «Konuştuğun gibi yaz» adları daha iyi anlar: kısaltılmış ya da farklı sırada yazılmış adlar; emin değilse «Şunu mu demek istediniz?» diye sorar.\n• Düzeltmeler ve kararlılık iyileştirmeleri.',
    'fr-FR': 'Nouveautés :\n• Des réglages plus clairs avec moins de lignes : tout tient en cinq groupes.\n• Une page de compte réorganisée, avec déconnexion, effacement des données et suppression du compte réunis à la fin.\n• « Écrivez comme vous parlez » comprend mieux les noms : noms abrégés ou dans un autre ordre, et demande « Vouliez-vous dire ? » en cas de doute.\n• Corrections et améliorations de stabilité.',
    'id': 'Yang baru:\n• Pengaturan lebih rapi dengan baris lebih sedikit: semuanya dalam lima kelompok yang jelas.\n• Halaman akun ditata ulang; keluar, hapus data, dan hapus akun kini bersama di bagian akhir.\n• «Tulis seperti berbicara» lebih memahami nama: nama yang disingkat atau urutannya berbeda, dan bertanya «Maksud Anda…?» bila ragu.\n• Perbaikan dan peningkatan stabilitas.',
}


def wn(loc):
    return WN.get(loc) or WN.get(loc.split('-')[0]) or next((v for k, v in WN.items() if k.split('-')[0] == loc.split('-')[0]), WN['en-US'])
