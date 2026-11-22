/// 使用・転載の禁止の表記の読み取り (D-646)。端末の中の規則だけ(依存の無い素の Dart)。
///
/// - **転載**(再配布・再投稿を含む)の断りは、その語と断りの組で読む。
/// - **使用・利用**はふつうの語なので、何の使用かを見る: 作品(画像・イラスト・アイコンなど)か、何も付かない「使用禁止」、
///   または「無断・二次・流用」のように他人の作品の使い方を指す語。「翻訳機使用」「敬語使用禁止」は読まない。
/// - **AI の学習だけ**・**商用だけ**の断りは読まない(画像の共有の断りではない)。
/// - 「使用OK」「使用可」「禁止していません」は読まない。
library;

/// 全角英数記号を半角に、飾り(異体字セレクタ・幅なし)を外して小文字へ。
String _fold(String s) => String.fromCharCodes([
      for (final c in s.runes)
        if (c != 0xFE0F && c != 0x200B)
          if (c == 0x3000) 0x20 else if (c >= 0xFF01 && c <= 0xFF5E) c - 0xFEE0 else if (c == 0x2019) 0x27 else c,
    ]).toLowerCase();

// ── 転載 ──

const _refusal = '禁止|禁じ(?:ます|ており|る)|禁ず|厳禁|不可|お断り|おことわり|ご遠慮|御遠慮|しないで|やめて|止めて|おやめ|お止め|だめ|ダメ|駄目|ng(?![a-z])|×|✕|✖|❌|🚫|🙅' // l10n-ignore
    '|許可しません|許可していません|許可しておりません|認めません|認めていません|お控え|控えて|要許可|許可制|要連絡'; // l10n-ignore
const _notRefusal = '(?!では(?:ない|ありません)|じゃ(?:ない|ありません)|していません|しません|しておりません)'; // l10n-ignore

// 日本語・中国語・韓国語は空白を詰めてから見る。「語」と「断り」の間は同じ文の中の 16 字まで、
// 間に「OK・歓迎・自由」などが挟まれば別の話(「転載可、AI学習禁止」)。
final _japanese = RegExp(
  '(?:転載|轉載|转载|再配布|二次配布|再投稿|再アップ|無断複製)' // l10n-ignore
  '(?:(?!ok|可能|(?<!不)可(?!否)|歓迎|自由|構いません|大丈夫)[^。!?\\n|]){0,16}?' // l10n-ignore
  '(?:$_refusal)$_notRefusal',
);

/// 「無断転載」だけでも断りとして読む(「無断転載OK」は除く)。
final _japaneseAlone = RegExp('無断(?:での|で|の)?転載(?!は?(?:ok|可(?:能)?|歓迎|自由))'); // l10n-ignore

final _chinese = RegExp(
  '(?:禁止|严禁|嚴禁|请勿|請勿|禁|勿|不要|不得|谢绝|謝絕|拒绝|拒絕)' // l10n-ignore
  '(?:任何|一切|擅自|未经授权|未經授權|私自|二次|無断)?(?:転載|转载|轉載|盗图|盜圖)' // l10n-ignore
  '|(?:未经|未經)[^。!?\\n]{0,6}(?:转载|轉載)', // l10n-ignore
);

final _korean = RegExp(
  '(?:전재|도용|재업로드|재업|퍼가기|리포스트|재배포)[^.!?\\n]{0,8}?(?:금지|불가|하지마|삼가)|무단(?:전재|도용|복제)|불펌', // l10n-ignore
);

// 英語は語の切れ目で見る。
final _english = [
  RegExp(r"\b(?:no|do\s*not|don'?t|never)[\s_-]*(?:re[\s-]?post|re[\s-]?upload|redistribut|reprint)"),
  RegExp(r"\b(?:do\s*not|don'?t|never)\s+(?:(?:use|copy|edit|steal|trace|save|share|modify)(?:\s*,\s*|\s+))+(?:(?:or|and|/)\s*)?re[\s-]?(?:post|upload)"),
  RegExp(r'\b(?:repost|re-post|reupload|re-upload|redistribut)(?:s|ing|ion)?\s*(?:of my (?:art|work|images|photos)\s*)?(?:(?:is|are)\s+)?(?:not allowed|not permitted|prohibited|forbidden|banned|ng\b|❌|🚫)'),
];

// ── 使用・利用(日本語) ──

final _useWord = RegExp(
  '(無断(?:での|で|の)?|二次|再)?(?:ご|御)?(使用|利用|流用|転用|使い回し|使わないで)', // l10n-ignore
);

/// 語の前にあってよいもの = 作品か、範囲の言い方。
final _useObject = RegExp(
  '(?:画像|写真|イラスト|イラ|絵|画|作品|創作物|創作|制作物|著作物|成果物|掲載物|アイコン|ヘッダー|トプ画|動画|漫画|マンガ|素材|コンテンツ|投稿|投稿内容|ポスト|ツイート|ノート|文章|小説|音源|楽曲|キャラ|キャラクター|うちの子|アバター|デザイン|ロゴ|グッズ|メディア|スクショ|スクリーンショット' // l10n-ignore
  '|一切|全て|すべて|全部|他者|他人|第三者|本人以外|勝手に|勝手な|勝手|無断で|無断|許可なく|許可無く|許可なし|許可無し|無許可|外部|他所|他媒体|他サイト|サイト外' // l10n-ignore
  '|転載|自作発言|トレス|トレース|複製|保存|加工|改変|編集|配布|販売)' // l10n-ignore
  '(?:等|など|類|全般)?(?:の|を|は|も|に|へ|で|や|と|及び|および|に関して|について|に対する)*(?:無断|勝手に|許可なく|無許可で)?\$', // l10n-ignore
);
final _particlesOnly = RegExp(r'^(?:の|を|は|も|で|への|での|や|と|及び|および|または|又は)*$'); // l10n-ignore

/// ここより前は別の文として捨てる(空白を詰めると「AI学習禁止 使用禁止」がつながるため)。
final _clauseEnd = RegExp('禁止|厳禁|不可|お断り|ご遠慮|歓迎|ください|下さい|です|ます|ok|ng(?![a-z])'); // l10n-ignore
final _run = RegExp(r'[\p{L}\p{N}ー]*$', unicode: true);
final _quotedRun = RegExp(r'''[\p{L}\p{N}ー()「」『』"']*$''', unicode: true);

/// AI の学習・商用だけの話。
final _otherPurpose = RegExp('(?<![a-z])ai(?![a-z])|人工知能|学習|(?<![a-z])(?:lora|llm)(?![a-z])|商用|商業|営利'); // l10n-ignore

/// 「使用・利用禁止」の 2 つ目は、1 つ目の読み方に従う。
final _followsUse = RegExp('(?:への|での|に|目的の)(?:使用|利用)(?:[・、,/や]|及び|および)\$'); // l10n-ignore

/// 空白で切れた「使用禁止」は何も付かないものとして読む。ただし前の語が明らかに作品でなければ読まない(「敬語 使用禁止」)。
final _notWorks = RegExp(
  '(?:語|口|機|機能|翻訳|文字|スタンプ|ツール|bot|ボット|フラッシュ|マクロ|チート|mod|タグ|リアクション|スラング|記号|暴言|火気|スマホ|携帯|端末|アプリ|ソフト|サービス|vpn|マイク)(?:の|を|は)?\$', // l10n-ignore
);

// 語の後ろは決まった形だけ(間を何でも許すと「使用ソフト: …、フォロー禁止」を読んでしまう)。
// 項目の間には必ず区切りが要る = 読み方が 1 通りで、長い文でも戻り読みが膨らまない。
const _items = '(?:(?:[・、,/&]|や|と|及び|および|並びに|または|又は)'
    '(?:無断|二次|再)?(?:使用|利用|流用|転用|転載|配布|投稿|複製|保存|加工|改変|編集|販売|引用|トレス|トレース|模写|自作発言|ai学習|学習|商用利用|スクショ)){0,10}'; // l10n-ignore
final _useRefused = RegExp(
  '^(?:すること|する事|するの|されること|される事)?$_items(?:等|など)?(?:\\([^)\\n]{0,20}\\))?'
  '(?:は|を|も|について|に関して|に関しては|:|一切|全面的に|全面|全て|すべて|固く|堅く|かたく|絶対に|絶対|原則|厳に){0,6}' // l10n-ignore
  '(?:$_refusal|許可は出していません)$_notRefusal',
);

/// 「無断使用」だけでも断りとして読む(OK が付くものは除く)。
final _useAllowed = RegExp('^$_items(?:等|など)?(?:は|も)?(?:ok|可|歓迎|自由|構いません|大丈夫|(?:は|を)?(?:禁止|禁じ)(?:では|じゃ|して(?:い|おり)ません))'); // l10n-ignore

/// 「使用した AI 学習は禁止」= 断っているのは AI の学習。
final _usedForOther = RegExp('^(?:した|して|する|しての)[^、,・/。\\n]{0,8}(?:ai|学習)'); // l10n-ignore

bool _japaneseUse(String compact, Set<int> afterSpace) {
  for (final m in _useWord.allMatches(compact)) {
    var before = compact.substring(m.start < 60 ? 0 : m.start - 60, m.start);
    if (_followsUse.hasMatch(before)) continue;
    final ends = _clauseEnd.allMatches(before);
    if (ends.isNotEmpty) before = before.substring(ends.last.end);
    final run = _run.firstMatch(before)!.group(0)!;
    final quoted = _quotedRun.firstMatch(before)!.group(0)!;
    // 「「AI学習」への使用」は括弧の中まで見る。「【注意】使用禁止」は何も付かないもの。
    if (_otherPurpose.hasMatch(_particlesOnly.hasMatch(run) ? quoted : run)) continue;
    final after = compact.substring(m.end, m.end + 120 > compact.length ? compact.length : m.end + 120);
    if (_usedForOther.hasMatch(after)) continue;
    final qualifier = m.group(1) ?? '';
    final word = m.group(2)!;
    final othersWork = qualifier.startsWith('無断') || qualifier == '二次' || word == '流用' || word == '転用' || word == '使い回し'; // l10n-ignore
    final aboutWorks = othersWork ||
        _particlesOnly.hasMatch(run) ||
        _useObject.hasMatch(run) ||
        (afterSpace.contains(m.start) && !_notWorks.hasMatch(run));
    if (!aboutWorks) continue;
    if (word == '使わないで' || _useRefused.hasMatch(after)) return true; // l10n-ignore
    if (qualifier.startsWith('無断') && !_useAllowed.hasMatch(after)) return true; // l10n-ignore
  }
  return false;
}

// ── 使用・利用(中国語・韓国語・英語) ──

final _chineseUse = RegExp(
  '(?:禁止|严禁|嚴禁|请勿|請勿|勿|不要|不得|谢绝|謝絕|拒绝|拒絕)(?:任何人|任何|一切|擅自|私自|随意|隨意|未经授权|未經授權|二次)?(?:使用|盗用|盜用|挪用)' // l10n-ignore
  '(?=\$|[^\\p{L}]|(?:我的|我|本人的?|本账号的?|本帳號的?)?(?:图|圖|画|畫|绘|繪|作品|头像|頭像|照片|素材|内容|內容|插画|插畫)|或|和|及|与|與)', // l10n-ignore
  unicode: true,
);
final _chineseOtherPurpose = RegExp('^[^。!?！？\\n;]{0,20}(?:ai|训练|訓練|人工智能|商业|商業)'); // l10n-ignore

final _koreanUse = RegExp(
  '(무단)?(?:사용|이용)(?:은|는|을|를)?(?:절대|일체|전면)?(?:금지|불가|하지마|하지말|삼가|ng)', // l10n-ignore
);
final _koreanObject = RegExp('(?:그림|이미지|사진|작품|일러스트|프사|아이콘|창작물|무단|2차|이차)(?:의)?\$'); // l10n-ignore
final _koreanOtherPurpose = RegExp('ai|학습|상업'); // l10n-ignore

const _enWorks = r'(?:art|arts|artwork|artworks|work|works|image|images|photo|photos|picture|pictures|pic|pics|illustration|illustrations|drawing|drawings|content|icon|icons|pfp|design|designs|ocs|characters|creations|media)\b';
final _englishUse = [
  RegExp(r"\b(?:no|do\s*not|don'?t|never)\s*(?:use|using|usage|reuse|re-use)(?:\s+(?:of|any|any of|my|our|these|the))*\s+" + _enWorks),
  RegExp(r"\b(?:no|do\s*not|don'?t|never)\s*(?:use|using|usage|reuse|re-use)(?:\s+(?:them|it|this|anything))?\s+without\s+(?:my\s+|prior\s+)?(?:permission|consent|asking)"),
  RegExp(r'\bno\s+unauthori[sz]ed\s+(?:use|usage)\b'),
  // 「Do not use.」だけ。
  RegExp(r"(?:^|[.!,;:\n|/])\s*(?:please\s+)?(?:do\s*not|don't)\s+use\s*(?=$|[.!,;\n|/❌🚫])"),
  RegExp(r'\b(?:use|usage|reuse)\s+(?:of\s+(?:my\s+|our\s+|these\s+)?' + _enWorks + r'\s*|without\s+(?:my\s+)?(?:permission|consent)\s*)(?:is\s+|are\s+)?(?:not allowed|not permitted|prohibited|forbidden|banned)'),
  RegExp(r'\bmy\s+' + _enWorks + r'\s+(?:may not|must not|cannot|can not) be (?:re)?used'),
];
final _englishOtherPurpose = RegExp(r'^[^.!?;\n]{0,24}?\b(?:for|to|in|as|with)\s+(?:any\s+)?(?:ai|train|training|machine learning|generative|llm|commercial)\b');

bool _otherLanguagesUse(String folded, String compact) {
  for (final r in _englishUse) {
    for (final m in r.allMatches(folded)) {
      if (!_englishOtherPurpose.hasMatch(folded.substring(m.end))) return true;
    }
  }
  for (final m in _chineseUse.allMatches(compact)) {
    if (_chineseOtherPurpose.hasMatch(compact.substring(m.end))) continue;
    if (_otherPurpose.hasMatch(_run.firstMatch(compact.substring(0, m.start))!.group(0)!)) continue;
    return true;
  }
  for (final m in _koreanUse.allMatches(compact)) {
    final run = _run.firstMatch(compact.substring(0, m.start))!.group(0)!;
    if (_koreanOtherPurpose.hasMatch(run)) continue;
    if (m.group(1) != null || run.isEmpty || _koreanObject.hasMatch(run)) return true;
  }
  return false;
}

/// [text] に使用・転載の禁止の表記があるか。
bool prohibitsReposting(String text) {
  if (text.trim().isEmpty) return false;
  final folded = _fold(text);
  for (final r in _english) {
    if (r.hasMatch(folded)) return true;
  }
  // 空白を詰めたものと、空白のすぐ後ろだった位置。
  final buffer = StringBuffer();
  final afterSpace = <int>{};
  var from = 0;
  for (final gap in RegExp(r'[^\S\n]+').allMatches(folded)) {
    buffer.write(folded.substring(from, gap.start));
    afterSpace.add(buffer.length);
    from = gap.end;
  }
  buffer.write(folded.substring(from));
  final compact = buffer.toString();
  for (final r in [_japanese, _japaneseAlone, _chinese, _korean]) {
    if (r.hasMatch(compact)) return true;
  }
  return _japaneseUse(compact, afterSpace) || _otherLanguagesUse(folded, compact);
}
