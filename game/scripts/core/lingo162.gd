extends Translation
## UI-162 display-layer English. Rules, saves and code keep the Chinese source
## text, so switching language can never change progress or a comparison.
const DATA = "res://data/lang/en.json"
const CACHE_LIMIT = 6000

static var english = false
static var _book
## QA hook: collects sentences assembled from fragments, or left untranslated.
static var audit: Dictionary = {}
static var missing: Dictionary = {}
static var auditing = false

var exact: Dictionary = {}
var patterns: Array = []
var phrases: Array = []
var openers: Array = []
var closers: Array = []
var cache: Dictionary = {}

static func apply(language: String) -> void:
	english = language=="en"
	if english:
		if _book==null:
			_book = new()
			_book._load()
		_book.locale = "en"
		if not TranslationServer.get_translation_object("en")==_book: TranslationServer.add_translation(_book)
		TranslationServer.set_locale("en")
	else:
		if _book!=null: TranslationServer.remove_translation(_book)
		TranslationServer.set_locale("zh_CN")

## The engine must not hold a scripted translation while scripts shut down.
static func release() -> void:
	if _book!=null: TranslationServer.remove_translation(_book)
	_book = null
	english = false

## For canvas drawing and window titles, which are not translated by controls.
static func say(source: String) -> String:
	return _book.english_for(source) if english and _book!=null else source

func _get_message(source: StringName, _context: StringName) -> StringName:
	return StringName(english_for(str(source)))

static func _has_han(value: String) -> bool:
	for i in range(value.length()):
		var c = value.unicode_at(i)
		if (c>=0x3400 and c<=0x9fff) or (c>=0x3000 and c<=0x303f) or c>=0xff00: return true
	return false

static func _han_count(value: String) -> int:
	var total = 0
	for i in range(value.length()):
		var c = value.unicode_at(i)
		if c>=0x3400 and c<=0x9fff: total += 1
	return total

func _load() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	if not data is Dictionary:
		push_error("English text could not be read")
		return
	var formats = RegEx.create_from_string("%[+0-9.]*[dfs]")
	for key in data:
		var source = str(key)
		var target = str(data[key])
		var found = formats.search_all(source)
		if found.is_empty():
			exact[source] = target
			# Fragments joined around a value keep their inner spacing only.
			if _han_count(source)>=1: phrases.append(source)
			continue
		var pattern = "(?s)^"
		var at = 0
		var longest = ""
		var weight = 0
		for hit in found:
			var piece = source.substr(at,hit.get_start()-at).replace("%%","%")
			if piece.length()>longest.length(): longest = piece
			weight += _han_count(piece)
			pattern += _quote(piece)+("(.*?)" if hit.get_string().ends_with("s") else "([+\\-−]?[0-9]+(?:\\.[0-9]+)?)")
			at = hit.get_end()
		var tail = source.substr(at).replace("%%","%")
		if tail.length()>longest.length(): longest = tail
		weight += _han_count(tail)
		patterns.append({"rule":RegEx.create_from_string(pattern+_quote(tail)+"$"),"key":longest,"to":target,"weight":weight})
	patterns.sort_custom(func(a,b):return a.weight>b.weight)
	for phrase in phrases:
		if _han_count(phrase.right(1))==0: openers.append(phrase)
		if _han_count(phrase.left(1))==0: closers.append(phrase)
	for list in [openers,closers]: list.sort_custom(func(a,b):return a.length()>b.length())
	phrases.sort_custom(func(a,b):return a.length()>b.length())

static func _quote(value: String) -> String:
	var out = ""
	for letter in value:
		out += ("\\"+letter) if letter in "\\^$.|?*+()[]{}" else letter
	return out

func english_for(source: String) -> String:
	if source.is_empty() or not _has_han(source): return source
	if cache.has(source): return cache[source]
	var result = _resolve(source,0)
	var text: String = result[0]
	if auditing and (result[1]>1): audit[source] = text
	if cache.size()>CACHE_LIMIT: cache.clear()
	cache[source] = text
	return text

## Returns [text, grade]. 0 is a whole entry, 1 a joined list of whole
## entries, 2 a sentence glued from phrases, 3 still contains Chinese.
func _resolve(source: String, depth: int) -> Array:
	if not _has_han(source): return [source,0]
	if exact.has(source): return [exact[source],0]
	if _han_count(source)==0:
		for pair in ["？?","！!","：:","，,","；;","。.","（(","）)","　 "]: source = source.replace(pair[0],pair[1])
		return [source,0]
	var bare = source.strip_edges().trim_prefix("　").trim_suffix("　")
	if bare!=source and not bare.is_empty() and exact.has(bare):
		var start = source.find(bare)
		return [_blank(source.substr(0,start))+str(exact[bare])+_blank(source.substr(start+bare.length())),0]
	if depth>6: return [source,3]
	for entry in patterns:
		if entry.weight<1 or not source.contains(entry.key): continue
		var hit: RegExMatch = entry.rule.search(source)
		if hit==null: continue
		var worst = 0
		var words: Array = []
		for i in range(1,hit.get_group_count()+1):
			var part = _resolve(hit.get_string(i),depth+1)
			worst = maxi(worst,part[1])
			words.append(part[0])
		if worst>=2: continue
		var text: String = entry.to
		for i in range(words.size()): text = text.replace("{%d}" % i,words[i])
		return [text,worst]
	# Captions built from a fixed opening or ending around another entry.
	for opener in openers:
		if source.begins_with(opener) and source!=opener:
			var rest = _resolve(source.substr(opener.length()),depth+1)
			if rest[1]<2: return [str(exact[opener])+rest[0],maxi(1,rest[1])]
	for closer in closers:
		if source.ends_with(closer) and source!=closer:
			var rest = _resolve(source.left(-closer.length()),depth+1)
			if rest[1]<2: return [rest[0]+str(exact[closer]),maxi(1,rest[1])]
	# Several cuts may fit. Keep the first one whose parts are all known.
	var best: Array = []
	if source.ends_with("）") and source.count("（")==1:
		var open = source.find("（")
		var outer = _resolve(source.left(open),depth+1)
		var inner = _resolve(source.substr(open+1,source.length()-open-2),depth+1)
		var closed = [(outer[0]+" " if open>0 else "")+"("+inner[0]+")",maxi(1,maxi(outer[1],inner[1]))]
		if closed[1]<2: return closed
		best = closed
	var quote = source.find("「")
	if quote>=0 and source.find("」",quote)>quote:
		var shut = source.find("」",quote)
		var before = _resolve(source.left(quote),depth+1)
		var inside = _resolve(source.substr(quote+1,shut-quote-1),depth+1)
		var after = _resolve(source.substr(shut+1),depth+1)
		var lead: String = before[0]
		if not lead.is_empty() and not lead.ends_with(" "): lead += " "
		var quoted = [lead+"\""+inside[0]+"\""+after[0],maxi(1,maxi(before[1],maxi(inside[1],after[1])))]
		if quoted[1]<2: return quoted
		if best.is_empty() or quoted[1]<best[1]: best = quoted
	# Ticks, numerals and roman marks beside a name are kept as they are.
	var first = 0
	var last = source.length()
	while first<last and _han_count(source[first])==0 and source.unicode_at(first)<0x3000: first += 1
	while last>first and _han_count(source[last-1])==0 and source.unicode_at(last-1)<0x3000: last -= 1
	if first>0 or last<source.length():
		var core = _resolve(source.substr(first,last-first),depth+1)
		if core[1]<2: return [source.left(first)+core[0]+source.substr(last),maxi(1,core[1])]
	for mark in [["\n","\n"],["    ·    ","    ·    "],["　·　","  ·  "],["  ·  ","  ·  "],[" · "," · "],["　","  "],[" / "," / "],["   ","   "],["。",". "],["；","; "],["：",": "],["，",", "],["、",", "],["|","|"],["  ","  "]]:
		if not source.contains(mark[0]): continue
		var pieces = source.split(mark[0])
		var joined = PackedStringArray()
		var grade = 1
		for piece in pieces:
			if piece.is_empty():
				joined.append("")
				continue
			# Entries usually carry their own full stop.
			var part = [exact[piece+"。"].trim_suffix("."),0] if mark[0]=="。" and exact.has(piece+"。") else _resolve(piece,depth+1)
			grade = maxi(grade,part[1])
			joined.append(part[0].trim_suffix(".") if mark[0]=="。" else part[0])
		var whole = mark[1].join(joined)
		if grade<2: return [whole.strip_edges(false,true) if mark[0]=="。" else whole,grade]
		if best.is_empty() or grade<best[1]: best = [whole,grade]
	if not best.is_empty(): return best
	# Last resort: glue the longest known phrases.
	var text = ""
	var at = 0
	var clean = true
	while at<source.length():
		var taken = ""
		var rest = source.substr(at)
		for phrase in phrases:
			if rest.begins_with(phrase):
				taken = phrase
				break
		var word = str(exact[taken]) if not taken.is_empty() else rest.left(1)
		if taken.is_empty() and _has_han(word): clean = false
		if not text.is_empty() and not text.ends_with(" ") and not word.begins_with(" ") and (not taken.is_empty() or _han_count(source.substr(maxi(0,at-1),1))>0) and word.left(1) not in ".,:;)%!?": text += " "
		text += word
		at += maxi(1,taken.length())
	if auditing: missing[source] = text
	return [text,2 if clean else 3]

static func _blank(value: String) -> String:
	return value.replace("　","  ")
