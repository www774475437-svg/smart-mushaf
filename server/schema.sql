CREATE TABLE IF NOT EXISTS sheikhs(
  id INTEGER PRIMARY KEY, slug TEXT UNIQUE NOT NULL, name TEXT NOT NULL, title TEXT DEFAULT '', kind TEXT DEFAULT 'sheikh',
  bio TEXT DEFAULT '', links TEXT DEFAULT '[]', accepts INTEGER DEFAULT 1, active INTEGER DEFAULT 1, ord INTEGER DEFAULT 100, at INTEGER);
CREATE TABLE IF NOT EXISTS staff(
  email TEXT PRIMARY KEY, uid TEXT DEFAULT '', name TEXT DEFAULT '', role TEXT NOT NULL, sheikh_id INTEGER, by TEXT DEFAULT '', at INTEGER, seen_at INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS invites(
  id INTEGER PRIMARY KEY, hash TEXT UNIQUE NOT NULL, email TEXT NOT NULL, name TEXT DEFAULT '', title TEXT DEFAULT '', role TEXT NOT NULL, kind TEXT DEFAULT 'sheikh',
  by TEXT, at INTEGER, until INTEGER, used_at INTEGER, revoked INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS chapters(id TEXT PRIMARY KEY, parent TEXT DEFAULT '', name TEXT NOT NULL, about TEXT DEFAULT '', ord INTEGER DEFAULT 100);
CREATE TABLE IF NOT EXISTS fatwas(
  id INTEGER PRIMARY KEY AUTOINCREMENT, ext TEXT UNIQUE, sheikh_id INTEGER NOT NULL, chapter TEXT NOT NULL DEFAULT 'mutafarriq',
  title TEXT NOT NULL, question TEXT DEFAULT '', summary TEXT DEFAULT '', answer TEXT NOT NULL, audio TEXT DEFAULT '', source TEXT DEFAULT '',
  state TEXT NOT NULL DEFAULT 'draft', featured INTEGER DEFAULT 0, modern INTEGER DEFAULT 0, session_id INTEGER,
  views INTEGER DEFAULT 0, yes INTEGER DEFAULT 0, no INTEGER DEFAULT 0, sig TEXT DEFAULT '', locked INTEGER DEFAULT 0,
  published_at INTEGER, updated_at INTEGER, by TEXT DEFAULT '');
CREATE INDEX IF NOT EXISTS f_pub ON fatwas(state, published_at DESC);
CREATE INDEX IF NOT EXISTS f_sheikh ON fatwas(sheikh_id, state, published_at DESC);
CREATE INDEX IF NOT EXISTS f_chapter ON fatwas(chapter, state, published_at DESC);
CREATE INDEX IF NOT EXISTS f_views ON fatwas(state, views DESC);
CREATE VIRTUAL TABLE IF NOT EXISTS fts USING fts5(title, question, answer, tokenize='unicode61');
CREATE TABLE IF NOT EXISTS refs(fatwa_id INTEGER, ref_id INTEGER, PRIMARY KEY(fatwa_id, ref_id));
CREATE INDEX IF NOT EXISTS refs_back ON refs(ref_id);
CREATE TABLE IF NOT EXISTS users(uid TEXT PRIMARY KEY, email TEXT, name TEXT DEFAULT '', mail_ok INTEGER DEFAULT 1, blocked INTEGER DEFAULT 0, at INTEGER);
CREATE TABLE IF NOT EXISTS questions(
  id INTEGER PRIMARY KEY AUTOINCREMENT, uid TEXT NOT NULL, name TEXT DEFAULT '', country TEXT DEFAULT '', text TEXT NOT NULL, chapter TEXT DEFAULT '',
  sheikh_id INTEGER, private INTEGER DEFAULT 0, state TEXT DEFAULT 'new', session_id INTEGER, parent INTEGER,
  answer TEXT DEFAULT '', draft TEXT DEFAULT '', answered_by INTEGER, fatwa_id INTEGER, at INTEGER, answered_at INTEGER, seen INTEGER DEFAULT 0);
CREATE INDEX IF NOT EXISTS q_state ON questions(state, at DESC);
CREATE INDEX IF NOT EXISTS q_uid ON questions(uid, at DESC);
CREATE TABLE IF NOT EXISTS saves(uid TEXT, fatwa_id INTEGER, at INTEGER, PRIMARY KEY(uid, fatwa_id));
CREATE TABLE IF NOT EXISTS votes(fatwa_id INTEGER, who TEXT, v INTEGER, PRIMARY KEY(fatwa_id, who));
CREATE TABLE IF NOT EXISTS sessions(id INTEGER PRIMARY KEY, sheikh_id INTEGER, title TEXT, about TEXT DEFAULT '', link TEXT DEFAULT '', starts INTEGER, ends INTEGER, closed INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS threads(id INTEGER PRIMARY KEY, kind TEXT, name TEXT DEFAULT '', key TEXT UNIQUE, at INTEGER);
CREATE TABLE IF NOT EXISTS members(thread INTEGER, email TEXT, read_at INTEGER DEFAULT 0, PRIMARY KEY(thread, email));
CREATE TABLE IF NOT EXISTS messages(id INTEGER PRIMARY KEY, thread INTEGER, by TEXT, text TEXT, question_id INTEGER, fatwa_id INTEGER, at INTEGER);
CREATE INDEX IF NOT EXISTS m_thread ON messages(thread, id DESC);
CREATE TABLE IF NOT EXISTS reports(id INTEGER PRIMARY KEY, fatwa_id INTEGER, text TEXT, at INTEGER, done INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS log(id INTEGER PRIMARY KEY, email TEXT, what TEXT, about TEXT, at INTEGER);
CREATE TABLE IF NOT EXISTS settings(k TEXT PRIMARY KEY, v TEXT);
CREATE TABLE IF NOT EXISTS outbox(id INTEGER PRIMARY KEY, kind TEXT, dest TEXT, data TEXT, tries INTEGER DEFAULT 0, at INTEGER);
CREATE TABLE IF NOT EXISTS hits(k TEXT PRIMARY KEY, n INTEGER, until INTEGER);

INSERT OR IGNORE INTO sqlite_sequence(name, seq) VALUES('fatwas', 1000);
INSERT OR IGNORE INTO sheikhs(id, slug, name, title, bio, links, ord, at) VALUES
 (1, 'salman-alemad', 'سلمان بن صالح العماد', 'الشيخ', '', '[["الموقع الرسمي","https://sh-salman.com"],["قناة تيليجرام","https://t.me/salmansalehalemad"],["يوتيوب","https://www.youtube.com/@salmanalimad"]]', 1, 0);
INSERT OR IGNORE INTO threads(id, kind, name, key, at) VALUES (1, 'group', 'مجلس المشايخ', 'majlis', 0);
INSERT OR IGNORE INTO chapters(id, parent, name, ord) VALUES
 ('aqeedah','','العقيدة',1),('manhaj','','المنهج والردود',2),('quran','','القرآن وعلومه',3),('hadith','','الحديث وعلومه',4),
 ('taharah','','الطهارة',5),('salah','','الصلاة',6),('janaiz','','الجنائز',7),('zakah','','الزكاة',8),('siyam','','الصيام',9),('hajj','','الحج والعمرة',10),
 ('muamalat','','البيوع والمعاملات',11),('nikah','','النكاح والأسرة',12),('talaq','','الطلاق والعِدد',13),('mawarith','','الوصايا والمواريث',14),
 ('aymaan','','الأيمان والنذور',15),('atimah','','الأطعمة والذبائح',16),('libas','','اللباس والزينة',17),('nisaa','','أحكام النساء',18),
 ('akhlaq','','الأخلاق والآداب',19),('adhkar','','الأذكار والأدعية',20),('ilm','','طلب العلم والدعوة',21),('mawaiz','','المواعظ والرقائق',22),('mutafarriq','','متفرقات',99);
INSERT OR IGNORE INTO chapters(id, parent, name, ord) VALUES
 ('tawhid','aqeedah','التوحيد والشرك',1),('asma','aqeedah','الأسماء والصفات',2),('iman','aqeedah','أركان الإيمان',3),('bida','aqeedah','البدع والمحدثات',4),
 ('wudu','taharah','الوضوء ونواقضه',1),('ghusl','taharah','الغسل',2),('tayammum','taharah','التيمم والمسح',3),('najasat','taharah','النجاسات',4),
 ('sifah','salah','صفة الصلاة',1),('sahw','salah','سجود السهو',2),('jamaah','salah','الجماعة والإمامة',3),('jumuah','salah','الجمعة والعيدان',4),('safar','salah','صلاة المسافر والمريض',5),('nawafil','salah','النوافل والوتر',6),
 ('mal','zakah','زكاة المال والتجارة',1),('fitr','zakah','زكاة الفطر',2),('sadaqah','zakah','الصدقة والوقف',3),
 ('muftirat','siyam','المفطرات',1),('qada','siyam','القضاء والكفارة',2),('tatawwu','siyam','صيام التطوع',3),
 ('buyu','muamalat','البيع والشراء',1),('riba','muamalat','الربا والقروض',2),('ijarah','muamalat','الإجارة والعمل',3),('sharikat','muamalat','الشركات والمعاملات الحديثة',4),
 ('khitbah','nikah','الخطبة والعقد',1),('ishrah','nikah','حقوق الزوجين',2),('awlad','nikah','تربية الأولاد',3),('waalidayn','nikah','بر الوالدين والأرحام',4),
 ('hayd','nisaa','الحيض والنفاس',1),('hijab','nisaa','الحجاب',2);
