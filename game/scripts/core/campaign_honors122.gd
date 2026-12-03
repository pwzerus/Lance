extends RefCounted
## Presentation derived from existing clears only. No rewards or save fields.
const Campaign=preload("res://scripts/core/campaign.gd")

static func cleared_levels(profile:Dictionary)->Dictionary:
	var result={}
	var raw:Variant=profile.get("campaign_cleared",[])
	if not raw is Array:return result
	for value in raw:
		if not (value is int or value is float):continue
		if value is float and (not is_finite(value) or value!=floor(value)):continue
		if value>=1 and value<=Campaign.COUNT:result[int(value)]=true
	return result

static func completed_chapters(profile:Dictionary)->Array[int]:
	var cleared=cleared_levels(profile)
	var completed:Array[int]=[]
	for chapter in range(Campaign.CHAPTERS.size()):
		var complete=true
		for number in range(chapter*Campaign.PER_CHAPTER+1,(chapter+1)*Campaign.PER_CHAPTER+1):
			if not cleared.has(number):complete=false;break
		if complete:completed.append(chapter)
	return completed

static func title(chapter:int)->String:
	return str(Campaign.CHAPTERS[chapter])+"优胜" if chapter>=0 and chapter<Campaign.CHAPTERS.size() else ""

static func highest_title(profile:Dictionary)->String:
	var completed=completed_chapters(profile)
	return title(completed[-1]) if not completed.is_empty() else ""

static func earned_title(profile:Dictionary,number:int,receipt:Dictionary,won:bool)->String:
	# award_level's first-clear receipt is the existing one-time boundary.
	# It also handles an old save whose final missing level is not its boss.
	if not won or number<1 or number>Campaign.COUNT or receipt.get("first_clear",false)!=true or receipt.get("level",0)!=number:return ""
	var chapter:int=(number-1)/Campaign.PER_CHAPTER
	return title(chapter) if chapter in completed_chapters(profile) else ""
