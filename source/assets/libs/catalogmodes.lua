CatalogModes = {}
local status = "END"

local fade = 0
local oldFade = 0

local animationTimer = Timer.new()

local modes = {}
local modesFade = {}
local Name = ""

local currentFilters = {}
local filterQueries = {}
local recentFilterTags = {}
local preserveFilterViewport=false
local filterSearchIndex
local pendingFilterSearch
local minSearchableOptions = 15
local loadedParser
local filterPages = {}
local filterPageSize = 100
local ArrowLeftIcon = Image:new(Graphics.loadImage("app0:assets/icons/left.png"))
local ArrowRightIcon = Image:new(Graphics.loadImage("app0:assets/icons/right.png"))
local currentChecked = {}
local currentLetters = {}
local currentLettersIndex = 1
local currentFinalLetter = 1
local currentTags = {}
local currentTagsIndex = 1
local currentFinalTag = 1
local currentFinalTagsData = {}

local itemsToDraw = {}

local nowMode = 1
local TOUCH_MODES = TOUCH_MODES
local slider = CreateSlider()
local selectedIndex = 0
local controlTimer = Timer.new()
local controlInterval = 400
local searchData = ""

local function setFinalTags()
	local filter = {}
	for j = 1, #currentFilters do
		local f = currentFilters[j]
		if f.Type == "check" then
			local list = {}
			for i = 1, #currentChecked[j] do
				if currentChecked[j][i] then
					list[#list + 1] = f.Tags[i]
				end
			end
			filter[#filter + 1] = list
			filter[f.Name] = list
		elseif f.Type == "checkcross" then
			local include = {}
			for i = 1, #currentChecked[j] do
				if currentChecked[j][i] == true then
					include[#include + 1] = f.Tags[i]
				end
			end
			local exclude = {}
			for i = 1, #currentChecked[j] do
				if currentChecked[j][i] == "cross" then
					exclude[#exclude + 1] = f.Tags[i]
				end
			end
			filter[#filter + 1] = {
				include = include,
				exclude = exclude
			}
			filter[f.Name] = filter[#filter]
		elseif f.Type == "radio" then
			filter[#filter + 1] = f.Tags[currentChecked[j]] or ""
			filter[f.Name] = f.Tags[currentChecked[j]] or ""
		end
	end
	currentFinalTagsData = filter
end

local function fold(text)
 local upper,lower={},{}
 for c in it_utf8('АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ') do upper[#upper+1]=c end
 for c in it_utf8('абвгдеёжзийклмнопрстуфхцчшщъыьэюя') do lower[#lower+1]=c end
 local map={}
 for i,c in ipairs(upper) do map[c]=lower[i] end
 return (text:gsub('[A-Z]',function(c) return string.char(c:byte()+32) end):gsub('[\194-\244][\128-\191]+',function(c) return map[c] or c end))
end

local function hasFilterSearch(f)
 -- Remote search results are not the full list.
 return f.Search or f.HasMore or #f.Tags >= minSearchableOptions
end

local filterMatches = {}

local function updateItemsDraw()
 itemsToDraw={}
 for k,f in ipairs(currentFilters) do
  itemsToDraw[#itemsToDraw+1]={data=f,type='filter',k=k}
  if f.visible and not hasFilterSearch(f) then
   for i, name in ipairs(f.Tags) do
    itemsToDraw[#itemsToDraw+1]={data=name,type='tag',k=k,i=i,f=f,pinned=false}
   end
  elseif f.visible then
   local seen={}
   local function add(i,pinned)
    if pinned and seen[i] then return end
    if pinned then seen[i]=true end
    itemsToDraw[#itemsToDraw+1]={data=f.Tags[i],type='tag',k=k,i=i,f=f,pinned=pinned==true}
   end
   local function active(i)
    if f.Type=='radio' then return currentChecked[k]==i and f.Tags[i]~=f.EmptyOption end
    return currentChecked[k][i]
   end
   -- Keep selections and recently disabled options visible for every query.
   for i in ipairs(f.Tags) do if active(i) then add(i,true) end end
   for _,name in ipairs(recentFilterTags[k] or {}) do
    for i,tag in ipairs(f.Tags) do if tag==name then add(i,true);break end end
   end
   itemsToDraw[#itemsToDraw+1]={type='search',k=k,f=f}
   if (filterPages[k] or 1) > 1 then
    itemsToDraw[#itemsToDraw+1]={type='pageprev',k=k,f=f}
   end
   local query=fold(filterQueries[k] or '')
   local count=0
   local page=filterPages[k] or 1
   local first=(page-1)*filterPageSize+1
   local last=page*filterPageSize
   for i,name in ipairs(f.Tags) do
    local folded=fold(name)
    if query=='' or folded:find(query,1,true)==1 then
     count=count+1
     if count>=first and count<=last then
      add(i)
     end
    end
   end
   filterMatches[k]=count
   local pages=math.max(1,math.ceil(count/filterPageSize))
   if page<pages or f.HasMore then
    itemsToDraw[#itemsToDraw+1]={type='more',k=k,f=f}
   end
   if page<pages then
    itemsToDraw[#itemsToDraw+1]={type='pagenext',k=k,f=f}
   end
  end
 end
end

local function beginFilterSearch(index,query)
 local f=currentFilters[index]
 if not f or not hasFilterSearch(f) then return end
 if pendingFilterSearch then pendingFilterSearch.Filter.Loading=false end
 recentFilterTags[index]={}
 preserveFilterViewport=false
 filterQueries[index]=query
 filterPages[index]=1
 if f.Search then
  local target={}
  pendingFilterSearch={Filter=f,Index=index,Result=target}
  f.Loading=true
  ParserManager.searchFilterOptions(f,query,target)
 end
 updateItemsDraw()
 for i,row in ipairs(itemsToDraw) do
  if row.type=='search' and row.k==index then selectedIndex=#modes+i;slider.Y=math.max(0,(i-1)*50-80);break end
 end
end

local function changeFilterPage(index,delta)
 local f=currentFilters[index]
 if not f then return end
 local pages=math.max(1,math.ceil((filterMatches[index] or 0)/filterPageSize))
 local page=(filterPages[index] or 1)+delta
 if page<1 then page=1 end
 if page>pages then page=pages end
 if page==(filterPages[index] or 1) then return end
 filterPages[index]=page
 preserveFilterViewport=false
 updateItemsDraw()
 for i,row in ipairs(itemsToDraw) do
  if row.type=='search' and row.k==index then
   selectedIndex=#modes+i
   slider.Y=math.max(0,(i-1)*50-80)
   break
  end
 end
end

local function activateFilterRow(index)
 local row=itemsToDraw[index]
 if not row then return end
 local f=currentFilters[row.k]
 if row.type=='filter' then
  f.visible=not f.visible
  updateItemsDraw()
  if f.visible and f.Search and not f.OptionsLoaded and not f.Loading then beginFilterSearch(row.k,filterQueries[row.k] or '') end
 elseif row.type=='search' or row.type=='more' then
  filterSearchIndex=row.k
  Keyboard.show(f.Name,filterQueries[row.k] or '',128,TYPE_DEFAULT,MODE_TEXT,OPT_NO_AUTOCAP)
 elseif row.type=='pageprev' then
  changeFilterPage(row.k,-1)
 elseif row.type=='pagenext' then
  changeFilterPage(row.k,1)
 elseif row.type=='tag' then
  local oldY=slider.Y
  local i=row.i
  if hasFilterSearch(f) then
   local history=recentFilterTags[row.k] or {}
   recentFilterTags[row.k]=history
   local function remember(name)
    if not name or name==f.EmptyOption then return end
    for n=#history,1,-1 do if history[n]==name then table.remove(history,n) end end
    table.insert(history,1,name)
   end
   if f.Type=='radio' then remember(f.Tags[currentChecked[row.k]]) end
   remember(f.Tags[i])
  end
  if f.Type=='radio' then
   if currentChecked[row.k]==i and f.EmptyOption then
    for n,name in ipairs(f.Tags) do if name==f.EmptyOption then currentChecked[row.k]=n;break end end
   else currentChecked[row.k]=i end
  elseif f.Type=='check' then currentChecked[row.k][i]=not currentChecked[row.k][i]
  elseif f.Type=='checkcross' then
   local value=currentChecked[row.k][i]
   if value=='cross' then currentChecked[row.k][i]=false
   elseif value==true then currentChecked[row.k][i]='cross'
   else currentChecked[row.k][i]=true end
  end
  updateItemsDraw()
  for n,item in ipairs(itemsToDraw) do
   if item.type=='tag' and item.k==row.k and item.i==i and item.pinned==row.pinned then
    selectedIndex=#modes+n
    slider.Y=math.max(0,oldY+(n-index)*50)
    preserveFilterViewport=true
    break
   end
  end
 end
end

local function applyFilterResults()
 local pending=pendingFilterSearch
 if not pending or not pending.Result.Done then return end
 pendingFilterSearch=nil
 local f=currentFilters[pending.Index]
 if f~=pending.Filter then return end
 f.Loading=false
 local options=pending.Result.Options
 if not options then return end
 local names,values,checked,seen={},{},{},{}
 local radio=f.Type=='radio'
 local old=currentChecked[pending.Index] or {}
 local selectedName=radio and f.Tags[old] or nil
 local function add(name,value,state)
  if seen[name] then return end
  names[#names+1]=name;values[name]=value;checked[#names]=state or false;seen[name]=true
 end
 if f.EmptyOption then add(f.EmptyOption,(f.Values or {})[f.EmptyOption]) end
 for i,name in ipairs(f.Tags) do
  local recent=false
  for _,tag in ipairs(recentFilterTags[pending.Index] or {}) do if tag==name then recent=true;break end end
  if (radio and name==selectedName) or (not radio and old[i]) or recent then
   add(name,(f.Values or {})[name],not radio and old[i])
  end
 end
 local added=0
 for _,option in ipairs(options) do
  if not seen[option.Name] and added<100 then add(option.Name,option.Value);added=added+1 end
 end
 f.Tags,f.Values,f.HasMore,f.OptionsLoaded=names,values,#options>100,true
 if radio then
  currentChecked[pending.Index]=1
  for i,name in ipairs(names) do if name==selectedName then currentChecked[pending.Index]=i end end
 else currentChecked[pending.Index]=checked end
 filterPages[pending.Index]=1
 updateItemsDraw()
end

local function getFiltersHeight()
	return #itemsToDraw*50
end

local function countFilterElements()
	return #itemsToDraw
end

---Updates scrolling movement
local function scrollUpdate()
	slider.Y = slider.Y + slider.V
	slider.V = slider.V / 1.12
	if math.abs(slider.V) < 0.1 then
		slider.V = 0
	end
	if slider.Y < 0 then
		slider.Y = 0
		slider.V = 0
	elseif slider.Y > (getFiltersHeight() - 544 + 40 + #modes * 50 + 8 + 6) then
		slider.Y = math.max(0, getFiltersHeight() - 544 + 40 + #modes * 50 + 8 + 6)
	end
end

local easingFunction = EaseInOutCubic

local function animationUpdate()
	if status == "START" then
		fade = easingFunction(math.min((Timer.getTime(animationTimer) / 500), 1))
	elseif status == "WAIT" then
		if fade == 0 then
			status = "END"
		end
		fade = 1 - easingFunction(math.min((Timer.getTime(animationTimer) / 500), 1))
	end
end

function CatalogModes.load(parser)
	preserveFilterViewport=false
	if pendingFilterSearch then pendingFilterSearch.Filter.Loading=false end
	loadedParser=parser
	recentFilterTags={}
	filterQueries={}
	filterPages={}
	filterSearchIndex=nil
	pendingFilterSearch=nil
	if parser and parser.ID and parser.ID ~= "IMPORTED" then
		modes = {}
		Name = parser.Name
		currentFinalLetter = 1
		currentFinalTagsData = {}
		if parser.getPopularManga then
			modes[#modes + 1] = "Popular"
		end
		if parser.getRandomManga then modes[#modes+1]="Random" end
		if parser.getLatestManga then
			modes[#modes + 1] = "Latest"
		end
		if parser.getAZManga then
			modes[#modes + 1] = "Alphabet"
		end
		if parser.getLetterManga and type(parser.Letters) == "table" then
			modes[#modes + 1] = "ByLetter"
			currentLetters = parser.Letters
			currentLettersIndex = 1
		end
		if parser.getTagManga and type(parser.Tags) == "table" then
			modes[#modes + 1] = "ByTag"
			currentTags = parser.Tags
			currentTagsIndex = 1
		end
		if parser.searchManga then
			modes[#modes + 1] = "Search"
		end
		modesFade = {}
		for i = 1, #modes do
			modesFade[modes[i]] = 0
		end
		currentFilters = parser.Filters or {}
		currentChecked = {}
		for k = 1, #currentFilters do
			local f = currentFilters[k]
			f.visible = false
			local default = f.Default
			if f.Type == "check" or f.Type == "checkcross" then
				currentChecked[k] = {}
				for i = 1, #f.Tags do
					currentChecked[k][i] = false
				end
				if default then
					if f.Type == "checkcross" then
						for i = 1, #default.include do
							for e = 1, #f.Tags do
								if f.Tags[e] == default.include[i] then
									currentChecked[k][e] = true
								end
							end
						end
						for i = 1, #default.exclude do
							for e = 1, #f.Tags do
								if f.Tags[e] == default.exclude[i] then
									currentChecked[k][e] = "cross"
								end
							end
						end
					elseif f.Type == "check" then
						for i = 1, #default do
							for e = 1, #f.Tags do
								if f.Tags[e] == default[i] then
									currentChecked[k][e] = true
								end
							end
						end
					end
				end
			elseif f.Type == "radio" then
				currentChecked[k] = 1
				if default then
					for e = 1, #f.Tags do
						if f.Tags[e] == default then
							currentChecked[k] = e
						end
					end
				end
			end
		end
		nowMode = 1
		searchData = ""
		slider.Y = -50
		updateItemsDraw()
	end
end

function CatalogModes.reloadFilters(parser)
	if loadedParser~=parser then return end
	local oldMode,oldSearch=nowMode,searchData
	local oldRecent,oldQueries,oldPages=recentFilterTags,filterQueries,filterPages
	local selected,selectedValues={},{}
	for k,f in ipairs(currentFilters) do
		local values={}
		if f.Type=="radio" then values[f.Tags[currentChecked[k]] or ""]=true
		else for i,name in ipairs(f.Tags) do if currentChecked[k][i] then values[name]=currentChecked[k][i] end end end
		selected[f.Name]=values
		selectedValues[f.Name]=f.Values or {}
	end
	CatalogModes.load(parser)
	nowMode,searchData=oldMode,oldSearch
	recentFilterTags,filterQueries,filterPages=oldRecent,oldQueries,oldPages
	for k,f in ipairs(currentFilters) do
		local values=selected[f.Name] or {}
		if f.Search then
			local seen={};for _,name in ipairs(f.Tags) do seen[name]=true end
			for _,name in ipairs(recentFilterTags[k] or {}) do
				if not seen[name] then
					f.Tags[#f.Tags+1]=name;seen[name]=true
					f.Values[name]=(selectedValues[f.Name] or {})[name]
					if f.Type~="radio" then currentChecked[k][#f.Tags]=false end
				end
			end
			for name in pairs(values) do
				if not seen[name] then
					f.Tags[#f.Tags+1]=name
					f.Values[name]=(selectedValues[f.Name] or {})[name]
					if f.Type~="radio" then currentChecked[k][#f.Tags]=false end
				end
			end
		end
		for i,name in ipairs(f.Tags) do
			if values[name] then
				if f.Type=="radio" then currentChecked[k]=i else currentChecked[k][i]=values[name] end
			end
		end
	end
	updateItemsDraw()
end

function CatalogModes.show()
	status = "START"
	oldFade = 1
	Timer.reset(animationTimer)
	selectedIndex = 0
end

local function setMode(id)
	if nowMode ~= id or modes[id] == "Random" or modes[id] == "Search" or modes[id] == "ByLetter" or modes[id] == "ByTag" then
		if modes[id] == "Search" then
			Keyboard.show(Language[Settings.Language].APP.SEARCH, searchData, 128, TYPE_DEFAULT, MODE_TEXT, OPT_NO_AUTOCAP)
			setFinalTags()
		else
			nowMode = id
			currentFinalLetter = currentLettersIndex
			currentFinalTag = currentTagsIndex
			status = "WAIT"
			Timer.reset(animationTimer)
			oldFade = fade
			Catalogs.terminate()
		end
	end
end

function CatalogModes.input(pad, oldpad, touch, oldtouch)
	if status == "START" then
		if TOUCH_MODES.MODE == TOUCH_MODES.NONE and oldtouch.x and touch.x and touch.x > 240 then
			TOUCH_MODES.MODE = TOUCH_MODES.READ
			slider.TouchY = touch.y
		elseif TOUCH_MODES.MODE ~= TOUCH_MODES.NONE and not touch.x then
			if TOUCH_MODES.MODE == TOUCH_MODES.READ and oldtouch.x then
				if oldtouch.x > 960 - 350 * fade * oldFade then
					if oldtouch.y > 40 + 8 + 50 * #modes then
						local id = math.floor((slider.Y + oldtouch.y - (40 + 8 + 50 * #modes)) / 50) + 1
						if id > 0 then
							activateFilterRow(id)
						end
					else
						local id = math.floor((oldtouch.y - 40) / 50) + 1
						if id > 0 and id <= #modes then
							setMode(id)
						end
					end
				end
			end
			TOUCH_MODES.MODE = TOUCH_MODES.NONE
		elseif touch.x then
			if touch.x < 960 - 350 * fade * oldFade then
				status = "WAIT"
				Timer.reset(animationTimer)
				oldFade = fade
			end
		end
		if Controls.check(pad, SCE_CTRL_CIRCLE) and not Controls.check(oldpad, SCE_CTRL_CIRCLE) or Controls.check(pad, SCE_CTRL_SQUARE) and not Controls.check(oldpad, SCE_CTRL_SQUARE) then
			status = "WAIT"
			Timer.reset(animationTimer)
			oldFade = fade
		elseif Controls.check(pad, SCE_CTRL_CROSS) and not Controls.check(oldpad, SCE_CTRL_CROSS) then
			if selectedIndex > 0 then
				if selectedIndex <= #modes then
					setMode(selectedIndex)
				else
					local id = selectedIndex - #modes
					if id > 0 then
						activateFilterRow(id)
					end
				end
			end
		end
		if touch.x then
			selectedIndex = 0
			controlInterval = 400
		elseif Timer.getTime(controlTimer) > controlInterval or (Controls.check(pad, SCE_CTRL_DOWN) and not Controls.check(oldpad, SCE_CTRL_DOWN) or Controls.check(pad, SCE_CTRL_UP) and not Controls.check(oldpad, SCE_CTRL_UP) or ((modes[selectedIndex] == "ByLetter" or modes[selectedIndex] == "ByTag") and (Controls.check(pad, SCE_CTRL_LEFT) and not Controls.check(oldpad, SCE_CTRL_LEFT) or Controls.check(pad, SCE_CTRL_RIGHT) and not Controls.check(oldpad, SCE_CTRL_RIGHT)))) then
			if Controls.check(pad, SCE_CTRL_DOWN + SCE_CTRL_UP + SCE_CTRL_LEFT + SCE_CTRL_RIGHT) then
				preserveFilterViewport=false
				if Controls.check(pad, SCE_CTRL_UP) then
					if selectedIndex == 0 then
						selectedIndex = 1
					elseif selectedIndex > 1 then
						selectedIndex = selectedIndex - 1
					end
				elseif Controls.check(pad, SCE_CTRL_DOWN) then
					if selectedIndex == 0 then
						selectedIndex = 1
					elseif selectedIndex < #modes + countFilterElements() then
						selectedIndex = selectedIndex + 1
					end
				elseif Controls.check(pad, SCE_CTRL_RIGHT) then
					if modes[selectedIndex] == "ByLetter" then
						currentLettersIndex = currentLettersIndex + 1
						if currentLettersIndex > #currentLetters then
							currentLettersIndex = 1
						end
					elseif modes[selectedIndex] == "ByTag" then
						currentTagsIndex = currentTagsIndex + 1
						if currentTagsIndex > #currentTags then
							currentTagsIndex = 1
						end
					end
				elseif Controls.check(pad, SCE_CTRL_LEFT) then
					if modes[selectedIndex] == "ByLetter" then
						currentLettersIndex = currentLettersIndex - 1
						if currentLettersIndex < 1 then
							currentLettersIndex = #currentLetters
						end
					elseif modes[selectedIndex] == "ByTag" then
						currentTagsIndex = currentTagsIndex - 1
						if currentTagsIndex < 1 then
							currentTagsIndex = #currentTags
						end
					end
				end
				if controlInterval > 50 then
					controlInterval = math.max(50, controlInterval / 2)
				end
				Timer.reset(controlTimer)
			else
				controlInterval = 400
			end
		end
		if TOUCH_MODES.MODE == TOUCH_MODES.READ then
			if math.abs(slider.V) > 0.1 or math.abs(touch.y - slider.TouchY) > 10 then
				TOUCH_MODES.MODE = TOUCH_MODES.SLIDE
			end
		elseif TOUCH_MODES.MODE == TOUCH_MODES.SLIDE then
			if touch.x and oldtouch.x then
				slider.V = oldtouch.y - touch.y
			end
		end
	end
end

function CatalogModes.update()
	applyFilterResults()
	if status ~= "END" then
		if selectedIndex > 0 and not preserveFilterViewport then
			slider.Y = slider.Y + ((selectedIndex - #modes) * 50 - 160 - slider.Y) / 8
		end
		animationUpdate()
		for i = 1, #modes do
			local v = modes[i]
			if nowMode == i then
				modesFade[v] = math.min(modesFade[v] + 0.1, 1)
			elseif selectedIndex == i then
				if modesFade[v] > 0.3 then
					modesFade[v] = math.max(modesFade[v] - 0.1, 0.3)
				else
					modesFade[v] = math.min(modesFade[v] + 0.1, 0.3)
				end
			else
				modesFade[v] = math.max(modesFade[v] - 0.1, 0)
			end
		end
		scrollUpdate()
		if Keyboard.getState() ~= RUNNING then
			if filterSearchIndex then
				if Keyboard.getState()==FINISHED then beginFilterSearch(filterSearchIndex,Keyboard.getInput()) end
				filterSearchIndex=nil
			elseif Keyboard.getState() == FINISHED then
				local data = Keyboard.getInput()
				recentFilterTags={}
				updateItemsDraw()
				Console.write('Searching for "' .. data .. '"')
				Catalogs.terminate()
				for i = 1, #modes do
					if modes[i] == "Search" then
						nowMode = i
						break
					end
				end
				searchData = data
				status = "WAIT"
				Timer.reset(animationTimer)
				oldFade = fade
				if data:gsub("%s", "") ~= "" then
					Notifications.push(string.format(Language[Settings.Language].NOTIFICATIONS.SEARCHING, data))
				end
			end
			Keyboard.clear()
		end
	end
end

function CatalogModes.draw()
	if status ~= "END" then
		local M = oldFade * fade
		Graphics.fillRect(0, 960, 0, 544, Color.new(0, 0, 0, 150 * M))
		Graphics.fillRect(960 - M * 350, 960, 40 + 8 + 50 * #modes, 544, Color.new(0, 0, 0))
		local start_i = math.floor((slider.Y - (40 + 8 + 50 * #modes)) / 50) + 1
		local y = 40 + 50 * #modes + 17 - slider.Y + (math.max(1, start_i) - 1) * 50
		for n = math.max(1, start_i), math.min(#itemsToDraw, start_i + 12) do
			if itemsToDraw[n].type == "filter" then
				local f = itemsToDraw[n].data
				Font.print(FONT16, 960 - M * 350 + 52, y, f.Name, COLOR_WHITE)
				if not f.visible then
					Graphics.drawImage(960 - M * 350 + 14, y - 1, ShowIcon.e)
				else
					Graphics.drawImage(960 - M * 350 + 14, y - 1, HideIcon.e)
				end
			elseif itemsToDraw[n].type == "search" or itemsToDraw[n].type == "more" then
				local row=itemsToDraw[n]
				local text=Language[Settings.Language].MODES.PrefixFilterSearch or Language[Settings.Language].MODES.FilterSearch or "Find options"
				if row.type=="more" then text=Language[Settings.Language].MODES.RefineFilterSearch or "Refine search (100+)"
				elseif row.f.Loading then text=Language[Settings.Language].MODES.LoadingFilters or "Loading..."
				elseif filterQueries[row.k] and filterQueries[row.k]~="" then text=text..": "..filterQueries[row.k] end
				Graphics.drawImage(960-M*350+34,y-1,SearchIcon.e)
				Font.print(FONT16,960-M*350+72,y,text,COLOR_ROYAL_BLUE)
			elseif itemsToDraw[n].type == "pageprev" or itemsToDraw[n].type == "pagenext" then
				local row=itemsToDraw[n]
				local page=filterPages[row.k] or 1
				local text
				if row.type=="pageprev" then
					text=string.format(Language[Settings.Language].MODES.PreviousPage or "Previous %d",filterPageSize)
					Graphics.drawImage(960-M*350+34,y-1,ArrowLeftIcon.e)
				else
					text=string.format(Language[Settings.Language].MODES.NextPage or "Next %d",filterPageSize)
					Graphics.drawImage(960-M*350+34,y-1,ArrowRightIcon.e)
				end
				Font.print(FONT16,960-M*350+72,y,text,COLOR_ROYAL_BLUE)
			elseif itemsToDraw[n].type == "tag" then
				local f = itemsToDraw[n].f
				local k = itemsToDraw[n].k
				local i = itemsToDraw[n].i
				local v = itemsToDraw[n].data
				if y - 1 > 544 then
					break
				end
				if y - 1 + 24 > 8 + 50 * #modes + 8 then
					if f.Type == "check" then
						if currentChecked[k][i] then
							Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, CheckboxCheckedIcon.e)
						else
							Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, CheckboxIcon.e)
						end
					elseif f.Type == "checkcross" then
						if currentChecked[k][i] then
							if currentChecked[k][i] == "cross" then
								Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, CheckboxCrossedIcon.e, Color.new(255, 255, 255, 100))
							else
								Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, CheckboxCheckedIcon.e)
							end
						else
							Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, CheckboxIcon.e)
						end
					elseif f.Type == "radio" then
						if currentChecked[k] == i then
							Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, RadioCheckedIcon.e)
						else
							Graphics.drawImage(960 - M * 350 + 14 + 20, y - 1, RadioIcon.e)
						end
					end
					if type(currentChecked[k]) == "table" and currentChecked[k][i] == "cross" then
						Font.print(FONT16, 960 - M * 350 + 52 + 20, y, v, Color.new(255, 255, 255, 100))
					else
						Font.print(FONT16, 960 - M * 350 + 52 + 20, y, v, COLOR_WHITE)
					end
				end
			end
			y = y + 50
		end
		Graphics.fillRect(960 - M * 350, 960, 0, 40 + 8 + 50 * #modes, Color.new(0, 0, 0))
		for i = 1, #modes do
			local v = modes[i]
			if v == "Random" then
				Graphics.drawImage(960-M*350+14,17+40+(i-1)*50-1,RefreshIcon.e,COLOR_ROYAL_BLUE)
			elseif v == "Popular" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, HotIcon.e, COLOR_GRADIENT(COLOR_GRAY, Color.new(255, 106, 0), modesFade[v]))
			elseif v == "Latest" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, HistoryIcon.e, COLOR_GRADIENT(COLOR_GRAY, Color.new(0, 188, 18), modesFade[v]))
			elseif v == "Search" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, SearchIcon.e, COLOR_GRADIENT(COLOR_GRAY, Color.new(255, 74, 58), modesFade[v]))
			elseif v == "ByLetter" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, LetterAIcon.e, COLOR_GRADIENT(COLOR_GRAY, Color.new(255, 216, 0), modesFade[v]))
			elseif v == "ByTag" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, TagIcon.e, COLOR_GRADIENT(COLOR_GRAY, Color.new(127, 201, 255), modesFade[v]))
			elseif v == "Alphabet" then
				Graphics.drawImage(960 - M * 350 + 14, 17 + 40 + (i - 1) * 50 - 1, AZIcon.e, COLOR_GRADIENT(COLOR_GRAY, COLOR_ROYAL_BLUE, modesFade[v]))
			end
			local text = Language[Settings.Language].MODES[modes[i]] or modes[i] or ""
			if modes[i] == "Search" and searchData:gsub("%s", "") ~= "" then
				text = text .. " : " .. searchData
			end
			if modes[i] == "ByLetter" then
				text = text .. " < " .. currentLetters[currentLettersIndex] .. " >"
			end
			if modes[i] == "ByTag" then
				text = text .. " < " .. currentTags[currentTagsIndex] .. " >"
			end
			Font.print(FONT16, 960 - M * 350 + 52, 17 + 40 + (i - 1) * 50, text, COLOR_GRADIENT(COLOR_GRAY, COLOR_WHITE, modesFade[v]))
			if i == selectedIndex then
				local y = 42 + (i - 1) * 50
				local selectedRedColor = Color.new(255, 255, 255, 100 * M * math.abs(math.sin(Timer.getTime(GlobalTimer) / 500)))
				local ks = math.ceil(2 * math.sin(Timer.getTime(GlobalTimer) / 100))
				for n = ks, ks + 1 do
					Graphics.fillEmptyRect(960 + 5 - 350 * M + n, 960 - 10 - n - 350 * M + 350, y + n + 2, y + 50 - n + 1, Color.new(255, 0, 51))
					Graphics.fillEmptyRect(960 + 5 - 350 * M + n, 960 - 10 - n - 350 * M + 350, y + n + 2, y + 50 - n + 1, selectedRedColor)
				end
			end
		end
		if selectedIndex > #modes then
			local y = 40 + 50 * #modes - slider.Y + 50 * (selectedIndex - #modes - 1) + 2
			local selectedRedColor = Color.new(255, 255, 255, 100 * M * math.abs(math.sin(Timer.getTime(GlobalTimer) / 500)))
			local ks = math.ceil(2 * math.sin(Timer.getTime(GlobalTimer) / 100))
			for n = ks, ks + 1 do
				Graphics.fillEmptyRect(960 + 5 - 350 * M + n, 960 - 10 - n - 350 * M + 350, y + n + 2, y + 50 - n + 1, Color.new(255, 0, 51))
				Graphics.fillEmptyRect(960 + 5 - 350 * M + n, 960 - 10 - n - 350 * M + 350, y + n + 2, y + 50 - n + 1, selectedRedColor)
			end
		end
		Graphics.fillRect(960 - (M - 1) * 350 - 5, 960, 40 + 8 + 50 * #modes, 544, COLOR_BLACK)
		if countFilterElements() > 7 then
			local h = getFiltersHeight() / (544 - 40 - 8 - 50 * #modes)
			Graphics.fillRect(960 - (M - 1) * 350 - 5, 960, 40 + 8 + 50 * #modes + (slider.Y) / h, 8 + 8 + 50 * #modes + (slider.Y + (544 - 8 - 8 - 50 * #modes)) / h, COLOR_WHITE)
		end
		Font.print(BONT30, 960 - (M - 0.5) * 350 - Font.getTextWidth(BONT30, Name) / 2, 4, Name, COLOR_WHITE)
	end
end

function CatalogModes.getStatus()
	return status
end

function CatalogModes.getFade()
	return fade * oldFade
end

function CatalogModes.getMangaMode()
	return modes[nowMode]
end

function CatalogModes.getSearchData()
	return searchData
end

function CatalogModes.getTagsData()
	return currentFinalTagsData
end

function CatalogModes.getLetter()
	return currentLetters[currentFinalLetter] or ""
end

function CatalogModes.getTag()
	return currentTags[currentFinalTag] or ""
end
