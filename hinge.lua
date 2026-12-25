-- hinge
-- K3: sound / mute
-- arc: shape chord
-- grid: tap to stay
-- center: arc chord
-- L/R: lower/higher
-- up/down: bright/dark
-- hold shift: 6 home
-- last four: pin 1-4
-- E2 scale, E3 glide
-- K2 + K3: save

engine.name="Hinge"
local T=include("lib/hinge_ui")
local H={name="hinge",e2="hi_scale",e3="hi_glide",proxy=8}
local floor,abs=math.floor,math.abs
local quick_home=6
local scales={
  {"major",0,2,4,5,7,9,11},
  {"minor",0,2,3,5,7,8,10},
  {"dorian",0,2,3,5,7,9,10},
  {"lydian",0,2,4,6,7,9,11},
  {"mixolydian",0,2,4,5,7,9,10},
  {"pentatonic",0,2,4,7,9},
  {"whole tone",0,2,4,6,8,10},
  {"chromatic",0,1,2,3,4,5,6,7,8,9,10,11}
}
local function pinned(v) return v.lock or #v.held>0 end
local function heard(v) return v.borrow and v.borrow.pitch or v.shifted or v.pitch end
function H:setup()
  self:option("hi_sound","sound",{"synth","church organ"},2)
  self:number("hi_bass","16 ft bass",0,100,62)
  self:number("hi_pipes","upper pipes",0,100,50)
  self.tone_dirty=true
  for _,id in ipairs({"hi_sound","hi_bass","hi_pipes"}) do
    params:set_action(id,function() self.tone_dirty=true end)
  end
  self:option("hi_grid","grid mode",{"fifth voice","latch","chords","chord map"},4)
  self:option("hi_keys","keyboard",{"fourths","bands"},1)
  self:number("hi_lead","fifth level",0,100,80)
  self:option("hi_glow","pitch glow",{"off","on"},2)
  self:option("hi_refresh","grid update",{"live","on pause"},1)
  self:option("hi_settle","ring settle",{"snap","glide"},1)
  self:option("hi_scale","scale",T.array(#scales,function(i) return scales[i][1] end),1)
  self:number("hi_glide","glide ms",5,900,95)
  self:option("hi_root","root",{"C","C#","D","Eb","E","F","F#","G","Ab","A","Bb","B"},1)
  self:number("hi_width","ticks / note",6,96,24)
  self:number("hi_drift","drift",0,100,32)
  self:number("hi_warm","brightness",0,100,49)
  self.voices=T.array(4,function(i)
    return {pitch=({60,64,67,71})[i],held={},lock=false}
  end)
  self.keys,self.changes={},{}
  params:set_action("hi_grid",function()
    self:release()
    self.key,self.home=nil,nil
  end)
  params:set_action("hi_keys",function() self:release() end)
  self.on=false
end
function H:range()
  local low=self.rows==4 and 32 or 48
  return low,low+16*self.rows-1
end
function H:map()
  local root=params:get("hi_root")-1
  local scale=params:get("hi_scale")
  local key=scale*1000+root*10+self.rows
  if self.key==key then return end
  if self.key and params:get("hi_grid")>=3 then self:release() end
  self.key=key
  self.root=root
  self.degrees=#scales[scale]-1
  local low,high=self:range()
  self.notes,self.allowed={},{}
  for j=2,#scales[scale] do self.allowed[(root+scales[scale][j])%12]=true end
  for n=low,high do
    if self.allowed[n%12] then self.notes[#self.notes+1]=n end
  end
  for _,v in ipairs(self.voices) do
    v.at,v.slide=nil,nil
    v.pitch=T.clamp(T.round(v.pitch),low,high)
  end
  if params:get("hi_grid")==4 then self:order() end
end
-- Fractional position in the current scale. Chromatic grid notes are valid
-- starts even when the arc destinations are restricted to a scale.
function H:index(p)
  local a=self.notes
  if p<=a[1] then return 1 end
  for j=2,#a do
    if p<=a[j] then return j-1+(p-a[j-1])/(a[j]-a[j-1]) end
  end
  return #a
end
function H:pitch_at(at)
  local j=floor(at)
  local u=at-j
  -- Soft shoulders around each scale degree, with a continuous pitch path.
  local f=0.32*u+0.68*u*u*(3-2*u)
  local a,b=self.notes[j],self.notes[j+1] or self.notes[j]
  return a+(b-a)*f
end
function H:place(v,at)
  v.at=at
  v.pitch=self:pitch_at(at)
end

-- Index chord spellings by their sounding pitch classes. A chord may
-- have two names (C6 / Am7), so prefer a root that is actually in the bass.
local names={"C","C#","D","Eb","E","F","F#","G","Ab","A","Bb","B"}
local palette={
  {"maj7", 2, 4,7,11},{"m7",-2, 3,7,10},{"7",0, 4,7,10},
  {"maj",2, 4,7},{"min",-2, 3,7},{"6",2, 4,7,9},{"m6",-2, 3,7,9},
  {"sus4",0, 5,7},{"sus2",0, 2,7},{"add9",1, 2,4,7},{"madd9",-1, 2,3,7},
  {"7sus4",0, 5,7,10},{"maj9",2, 2,4,11},{"m9",-2, 2,3,10},
  {"9",1, 2,4,10},{"m7b5",-2, 3,6,10},{"dim7",-2, 3,6,9},
  {"maj7#11",2, 4,6,11},{"mMaj7",-1, 3,7,11},{"6/9",1, 2,4,9},
  {"m6/9",-1, 2,3,9},{"7b9",-1, 1,4,10},{"7#9",-1, 3,4,10},
  {"aug",2, 4,8},{"dim",-2, 3,6},{"9sus4",0, 2,5,10},
  {"maj7sus4",1, 5,7,11},{"7#5",1, 4,8,10},{"7b5",-1, 4,6,10}
}
local masks,bit={},{}
for n=0,127 do bit[n]=1 << (n%12) end
for _,kind in ipairs(palette) do
  for root=0,11 do
    local m=bit[root]
    for i=3,#kind do m=m | bit[root+kind[i]] end
    local label={kind=kind[1],root=root,name=names[root+1]..kind[1],color=kind[2]}
    if not masks[m] then masks[m]={default=label} end
    masks[m][root]=masks[m][root] or label
  end
end
local function identify(m,bass)
  local labels=masks[m]
  if labels then return labels[bass%12] or labels.default end
end
local function resting(h,v)
  return v.at and h.notes[T.round(v.at)] or T.round(v.pitch)
end
function H:center()
  self.mx,self.my=8,2*self.rows
  self.field,self.pending,self.recent=nil,nil,{}
  self.home=nil
end
function H:order()
  local voices=self.voices
  -- Keep pins attached to their notes when importing crossed old sessions.
  for i=2,4 do
    local j=i
    while j>1 and voices[j].pitch<voices[j-1].pitch do
      voices[j],voices[j-1]=voices[j-1],voices[j]
      voices[j].sent_pitch,voices[j-1].sent_pitch=nil,nil
      j=j-1
    end
  end
  local low,high=self:range()
  self.groups,self.group={},{}
  local i=1
  while i<=4 do
    local first=i
    while i<=4 and not voices[i].lock do i=i+1 end
    if first<i then
      local b={first=first,last=i-1,lo=low,hi=i<=4 and voices[i].pitch or high}
      self.groups[#self.groups+1]=b
      for j=first,i-1 do self.group[j]=b end
    end
    if i<=4 then low=voices[i].pitch end
    i=i+1
  end
  self:center()
  local saved=self.saved_map
  self.saved_map=nil
  if saved and saved.key==self.key then
    self.home=saved.home
    -- A layout update can put a saved chord under another pad. Locate
    -- the sounding voicing rather than showing an unrelated selection.
    self:build_field()
    for y,row in ipairs(self.field) do
      for x,v in pairs(row) do
        local match=true
        for i,n in ipairs(v.notes) do
          if n~=voices[i].pitch then match=false; break end
        end
        if match then self.mx,self.my=x,y; return end
      end
    end
    self:center()
  end
end
-- Predict the same landing as tick, including a chromatic neighbour that
-- stops a ring short of its next scale degree.
function H:landing(i)
  local v=self.voices[i]
  local pitch=resting(self,v)
  if v.at then
    for j=1,4 do
      local other=self.voices[j]
      if not other.at then
        if j<i then pitch=math.max(pitch,other.pitch) end
        if j>i then pitch=math.min(pitch,other.pitch) end
      end
    end
  end
  return pitch
end
function H:shape()
  if not self.home then self.home=T.array(4,function(i) return self:landing(i) end) end
  return self.home
end
local function same(a,b)
  return a and b and a[1]==b[1] and a[2]==b[2] and a[3]==b[3] and a[4]==b[4]
end
-- Completed maps are immutable. Keep the last eight for sweeps back
-- across the same pitches. center() clears them on layout or pin changes.
function H:show_field(field)
  local recent=self.recent
  recent[#recent+1]=self.field
  if #recent>8 then table.remove(recent,1) end
  self.field,self.pending=field,nil
end
function H:preview()
  local mid=2*self.rows
  self.mx,self.my=8,mid
  local pause=params:get("hi_refresh")==2
  local chord={self:landing(1),self:landing(2),self:landing(3),self:landing(4)}
  if same(chord,self.home) then
    if pause and self.pending then self.pending.start=util.time()+0.16 end
    return
  end
  -- Cancel the obsolete search. Only the newest target needs a map.
  self.home,self.pending=chord,nil
  if not self.field or same(chord,self.field[mid][8].notes) then return end
  for i=#self.recent,1,-1 do
    if same(chord,self.recent[i][mid][8].notes) then
      self:show_field(table.remove(self.recent,i))
      return
    end
  end
  self.pending={start=util.time()+(pause and 0.16 or 0.012)}
end
-- Held and saved chromatic chord tones stay exact. Only the ring being
-- turned moves on the underlying scale. The others can receive a push.
function H:push(i,d)
  local b=self.group[i]
  if not b then return end
  local dir=d>0 and 1 or -1
  local v=self.voices[i]
  local pos=v.at or self:index(v.pitch)
  local at=T.clamp(pos+d/params:get("hi_width"),1,#self.notes)
  local pitch=T.clamp(self:pitch_at(at),b.lo,b.hi)
  if dir*(pitch-v.pitch)<=0 then return end
  local tones={}
  for _,w in ipairs(self.voices) do tones[resting(self,w)%12]=true end
  if pitch~=self:pitch_at(at) then at=nil end
  v.pitch,v.at,v.slide,v.settle=pitch,at,nil,0.16
  for j=i+dir,dir>0 and b.last or b.first,dir do
    local neighbor=self.voices[j]
    if dir*(pitch-neighbor.pitch)<0 then break end
    local next_voice=self.voices[j+dir]
    local limit=next_voice and next_voice.pitch or (dir>0 and b.hi or b.lo)
    local landing
    -- Prefer a consonant chord tone, then an in-key third, fourth or fifth.
    -- Don't shove a whole stack an octave just to make room for one finger.
    for pass=1,2 do
      for _,span in ipairs({3,4,5,7}) do
        local p=T.round(pitch)+dir*span
        if dir*(limit-p)>=0 and (pass==1 and tones[p%12] or pass==2 and self.allowed[p%12]) then
          landing=p
          break
        end
      end
      if landing then break end
    end
    if landing then
      neighbor.pitch,neighbor.at,neighbor.slide=landing,nil,nil
      break
    end
    -- No room for an interval. Share the moving pitch until there is room.
    neighbor.pitch,neighbor.at,neighbor.slide,neighbor.settle=pitch,at,nil,0.16
  end
  self:preview()
end

-- The two axes and four quadrants have distinct jobs. A move to the
-- left/right must lower/raise the sum of the four pitches. A move above
-- or below home must have the corresponding harmonic colour.
local function place_chords(field,mid,home,options,simple,check)
  local root=identify(bit[home[1]] | bit[home[2]] | bit[home[3]] | bit[home[4]],home[1])
  local tonic=root and root.root or home[1]%12
  local function put(x,y,v)
    if not v then return end
    v.placed=true
    local a,b,c,d=table.unpack(v.notes)
    local close=b-a==1 or c-b==1 or d-c==1
    local harsh=v.kind=="dim" or v.kind=="dim7" or v.kind=="7b9"
      or v.kind=="7#9" or v.kind=="7b5" or v.kind=="7#5" or v.kind=="m7b5"
    if v.outside>=2 or harsh or (close and v.outside>0) then
      v.light=1
    elseif v.outside==0 and not close and (simple[v.kind] or v.common>=2) then
      v.light=13
    else
      v.light=5
    end
    field[y][x]=v
  end
  -- On the middle row use one-way movement, ordered by total distance.
  -- The middle column favours changing quality with very little travel.
  local horiz,vert={[-1]={},[1]={}},{[-1]={},[1]={}}
  local sector={[-1]={[-1]={},[1]={}},[1]={[-1]={},[1]={}}}
  for index,v in ipairs(options) do
    if index%48==0 then check() end
    local dx=v.tilt<0 and -1 or 1
    local dy=v.color>0 and -1 or 1
    if v.tilt~=0 then
      local n=v.notes
      local one_way=(n[1]-home[1])*dx>=0 and (n[2]-home[2])*dx>=0
        and (n[3]-home[3])*dx>=0 and (n[4]-home[4])*dx>=0
      if one_way then
        local h=horiz[dx]
        local step=abs(v.tilt)
        h[step]=h[step] or {}
        local list=h[step]
        list[#list+1]=v
      end
    end
    if v.color~=0 then
      local col=vert[dy]
      col[#col+1]=v
      if v.tilt~=0 then
        local q=sector[dy][dx]
        q[#q+1]=v
      end
    end
  end
  local function vertical(dir,r)
    check()
    local best,distance=nil,math.huge
    for _,v in ipairs(vert[dir]) do
      if v.score>distance then break end
      local d=v.score+4*abs(v.tilt)+(2-abs(v.color))*6
      if v.root~=tonic then d=d+14 end
      if not v.placed and d<distance then best,distance=v,d end
    end
    put(8,mid+dir*r,best)
  end
  vertical(-1,1)
  vertical(1,1)
  for dir=-1,1,2 do
    local x=8
    for step=1,24 do
      local list=horiz[dir][step]
      if list then
        local best,distance=nil,math.huge
        for _,v in ipairs(list) do
          local d=v.score+5*v.outside+(v.color~=0 and 14 or 0)
          if not v.placed and d<distance then best,distance=v,d end
        end
        if best then x=x+dir; put(x,mid,best) end
        if x==1 or x==16 then break end
      end
    end
  end
  for dir=-1,1,2 do
    for r=2,mid-1 do vertical(dir,r) end
  end
  -- Each quadrant is already sorted by voice-leading cost. Work outward
  -- within that quadrant, never filling a gap from the opposite side.
  for dy=-1,1,2 do
    for dx=-1,1,2 do
      local q=sector[dy][dx]
      local index=1
      local function fill(a,b)
        if b>=mid or 8+dx*a<1 then return end
        while q[index] and q[index].placed do index=index+1 end
        if not q[index] then return end
        put(8+dx*a,mid+dy*b,q[index])
        index=index+1
      end
      for r=1,8 do
        for k=1,r-1 do fill(r,k);fill(k,r) end
        fill(r,r)
      end
    end
  end
end

-- Precompute the quality penalty for each possible bass and harmony.
-- A zero penalty is still a known chord. nil means an unnamed voicing.
local simple={maj7=true,m7=true,maj=true,min=true,["7"]=true,["6"]=true,m6=true,
  sus4=true,sus2=true,add9=true,madd9=true}
local penalties={}
for bass=0,11 do
  local row={}
  for mask,labels in pairs(masks) do
    row[mask]=simple[(labels[bass] or labels.default).kind] and 0 or 9
  end
  penalties[bass]=row
end

function H:compute_field(home,check)
  local low,high=self:range()
  local lo,hi,cost,foreign={},{},{},{}
  for p=low,high do foreign[p]=self.allowed[p%12] and 0 or 1 end
  for i,p in ipairs(home) do
    local span=self.voices[i].lock and 0 or 6
    lo[i],hi[i]=math.max(low,p-span),math.min(high,p+span)
    cost[i]={}
    for q=lo[i],hi[i] do
      local d=abs(q-p)
      cost[i][q]=d==0 and 0 or 6+3*d+d*d+2*foreign[q]
    end
  end
  local mid=2*self.rows
  local field={}
  for y=1,2*mid-1 do field[y]={} end
  local A,B,C,D=table.unpack(home)
  local root=identify(bit[A] | bit[B] | bit[C] | bit[D],A)
  field[mid][8]={notes=home,title=root and root.name or "shape",common=4}

  -- Store just three scores per pitch-class set. Four offsets in the
  -- low 16 bits preserve lexicographic order for ties. No per-voicing
  -- tables are allocated in the inner search.
  local best,second,third,extras={},{},{},{}
  local ca,cb,cc,cd=table.unpack(cost)
  local max=math.max
  for a=lo[1],hi[1] do
    local penalty=penalties[a%12]
    local abit=bit[a]
    for b=max(a,lo[2]),hi[2] do
      check()
      local ab=abit | bit[b]
      local cab=ca[a]+cb[b]
      local outside=foreign[a]+foreign[b]
      local base=((a-lo[1])<<12) | ((b-lo[2])<<8)
      local tight=(b-a==1 and 8 or 0)
      for c=max(b,lo[3]),hi[3] do
        local abc=ab | bit[c]
        local weight=cab+cc[c]
        local bias=(outside+foreign[c])*5+tight
        local duplicate=a==b or b==c
        local packed=base+((c-lo[3])<<4)-lo[4]
        for d=max(c,lo[4]),hi[4] do
          local mask=abc | bit[d]
          local extra=penalty[mask]
          local w=weight+cd[d]
          if extra then
            local score=w+extra+bias+foreign[d]*5+((duplicate or c==d) and 34 or 0)
            local k=(score<<16)+packed+d
            if w>0 and (not third[mask] or k<third[mask]) then
              if not best[mask] or k<best[mask] then
                third[mask],second[mask],best[mask]=second[mask],best[mask],k
              elseif not second[mask] or k<second[mask] then
                third[mask],second[mask]=second[mask],k
              else third[mask]=k end
            end
          elseif w>0 and w<=36 and (a==A or foreign[a]==0) and (b==B or foreign[b]==0)
              and (c==C or foreign[c]==0) and (d==D or foreign[d]==0) then
            local changes=(a~=A and 1 or 0)+(b~=B and 1 or 0)+(c~=C and 1 or 0)+(d~=D and 1 or 0)
            if changes<=2 then
              local score=w+18+bias+foreign[d]*5+((duplicate or c==d) and 34 or 0)
              extras[#extras+1]=(score<<16)+packed+d
            end
          end
        end
      end
    end
  end
  local keys={}
  for mask,k in pairs(best) do
    keys[#keys+1]=k
    if second[mask] then keys[#keys+1]=second[mask]+(12<<16) end
    if third[mask] then keys[#keys+1]=third[mask]+(24<<16) end
  end
  if #keys<40 then
    for _,k in ipairs(extras) do keys[#keys+1]=k end
  end
  check()
  table.sort(keys)
  check()
  local candidates={}
  for i,k in ipairs(keys) do
    if i%48==0 then check() end
    local a,b=lo[1]+((k>>12)&15),lo[2]+((k>>8)&15)
    local c,d=lo[3]+((k>>4)&15),lo[4]+(k&15)
    local mask=bit[a] | bit[b] | bit[c] | bit[d]
    local label=identify(mask,a)
    candidates[i]={notes={a,b,c,d},kind=label and label.kind,root=label and label.root,score=k>>16,
      common=(a==A and 1 or 0)+(b==B and 1 or 0)+(c==C and 1 or 0)+(d==D and 1 or 0),
      title=label and label.name or "shift",tilt=a+b+c+d-A-B-C-D,color=label and label.color or 0,
      outside=foreign[a]+foreign[b]+foreign[c]+foreign[d],mask=mask}
  end
  place_chords(field,mid,home,candidates,simple,check)
  return field
end

local function immediate() end
function H:build_field()
  -- Only layout changes and initial loading need a first map. An arc
  -- gesture always leaves a complete playable field on the display.
  if not self.field then self.field=self:compute_field(self:shape(),immediate) end
end

function H:refresh_preview()
  local job=self.pending
  local now=util.time()
  if now<job.start then return end
  if not job.worker then
    local function check()
      if util.time()>=job.deadline then coroutine.yield() end
    end
    job.worker=coroutine.create(function() return self:compute_field(self.home,check) end)
  end
  -- Run after the pitch commands. Give input and drawing a turn every
  -- ~2 ms of search work, even if all four voices are far apart.
  job.deadline=now+0.002
  local ok,field=coroutine.resume(job.worker)
  if not ok then error(field) end
  if field then
    self:show_field(field)
  end
end

function H:land(x,y)
  self:build_field()
  local mid=2*self.rows
  local target=self.field[y] and self.field[y][x]
  if not target then return false end
  if self.pending then
    if x==8 and y==mid then
      target={notes=self.home}
      self.pending.start=0
    else
      -- A tap during a search plays the visible pad and holds its map.
      self.home,self.pending=self.field[mid][8].notes,nil
    end
  end
  self.mx,self.my=x,y
  for i,v in ipairs(self.voices) do
    v.pitch,v.at,v.slide=target.notes[i],nil,nil
  end
  return true
end

function H:map_pad(x,y,z)
  if y==4*self.rows then
    if x<12 then return self:hold_shift(x,true,z) end
    if x==12 then return end
    if z==1 then
      for _,v in ipairs(self.voices) do
        v.pitch=T.round(heard(v))
        v.at,v.slide=nil,nil
      end
      self:release()
      local v=self.voices[x-12]
      v.lock=not v.lock
      self.focus=x-12
      self:order()
    end
  elseif z==1 then
    if self:land(x,y) then self:release(); self.on=true end
  end
end

-- A quick shift is temporary. Preserve a borrowed chord's exact intervals
-- while moving its root along the scale. In-key shapes move diatonically.
function H:quick(steps)
  local parallel=self.my~=2*self.rows or self.mx~=8
  for _,v in ipairs(self.voices) do
    if not self.allowed[resting(self,v)%12] then parallel=true end
  end
  local start=self:index(self.voices[1].pitch)
  local a=T.round(start)
  local distance=self.notes[T.clamp(a+steps,1,#self.notes)]-self.notes[a]
  for _,b in ipairs(self.groups) do
    local first,last=self.voices[b.first],self.voices[b.last]
    local delta=T.clamp(distance,b.lo-first.pitch,b.hi-last.pitch)
    local n=T.clamp(steps,math.ceil(self:index(b.lo))-self:index(first.pitch),
      floor(self:index(b.hi))-self:index(last.pitch))
    for i=b.first,b.last do
      local v=self.voices[i]
      if parallel then v.shifted=v.pitch+delta
      else
        local at=v.at or self:index(v.pitch)
        v.shifted=T.clamp(self:pitch_at(T.clamp(at+n,1,#self.notes)),b.lo,b.hi)
      end
    end
  end
end

-- Keep arc edits in the home voicing. A grid chord adds a temporary
-- scale-degree offset, and a borrowed note sits above both.
function H:project(v)
  v.shifted=nil
  if not v.offset or v.offset==0 or v.lock then return end
  local at=v.at or T.round(self:index(v.pitch))
  v.shifted=self:pitch_at(T.clamp(at+v.offset,1,#self.notes))
end
function H:arrange()
  local change=self.changes[#self.changes]
  for _,v in ipairs(self.voices) do v.offset,v.shifted=nil,nil end
  if not change then return end
  local mapped=params:get("hi_grid")==4
  local steps=change.x-(mapped and quick_home or 1)
  if steps==0 then return end
  if mapped then return self:quick(steps) end
  local home=T.array(4,function(i) return T.round(self:index(self.voices[i].pitch)) end)
  local function fit(n)
    while n>#self.notes do n=n-self.degrees end
    while n<1 do n=n+self.degrees end
    return n
  end
  if change.parallel then
    for i,v in ipairs(self.voices) do v.offset=fit(home[i]+steps)-home[i] end
  else
    -- Try each of the 24 voice assignments, keeping common tones and
    -- avoiding crossings or accidental unisons. Recompute only on a gesture.
    local best,used,dest=math.huge,{},{}
    local function try(i,cost)
      if cost>=best then return end
      if i>4 then
        best=cost
        for k,v in ipairs(self.voices) do v.offset=dest[k]-home[k] end
        return
      end
      for j=1,4 do
        if not used[j] then
          local target=home[j]+steps
          target=fit(target+self.degrees*T.round((home[i]-target)/self.degrees))
          if self.voices[i].lock then target=home[i] end
          local d=self.notes[target]-self.notes[home[i]]
          local score=cost+d*d+(d~=0 and 6 or 0)
          for k=1,i-1 do
            if target==dest[k] and home[i]~=home[k] then score=score+80 end
            if (home[i]-home[k])*(target-dest[k])<0 then score=score+40 end
          end
          used[j],dest[i]=true,target
          try(i+1,score)
          used[j]=nil
        end
      end
    end
    try(1,0)
  end
  for _,v in ipairs(self.voices) do self:project(v) end
end
function H:chord_pad(r,x,z)
  local parallel=r==self.rows
  if parallel and x>=13 then
    if z==1 then
      local v=self.voices[x-12]
      v.lock=not v.lock
      if v.at then v.pitch=self.notes[T.round(v.at)] end
      v.borrow,v.at,v.slide=nil,nil,nil
      self:arrange()
    end
    return
  end
  if x>self.degrees then return end
  self:hold_shift(x,parallel,z)
end
function H:hold_shift(x,parallel,z)
  for k=#self.changes,1,-1 do
    local h=self.changes[k]
    if h.x==x and h.parallel==parallel then table.remove(self.changes,k) end
  end
  if z==1 then
    self.changes[#self.changes+1]={x=x,parallel=parallel}
    self.on=true
  end
  self:arrange()
end
function H:borrow(i,r,x,z,note)
  local low,high=self:range()
  while note<low do note=note+12 end
  while note>high do note=note-12 end
  local nearest,distance=nil,math.huge
  for _,v in ipairs(self.voices) do
    local h=v.borrow
    if h and h.ring==i and h.row==r and h.x==x then v.borrow=nil; return end
    local d=abs(heard(v)-note)
    if not pinned(v) and not h and d<distance then nearest,distance=v,d end
  end
  if z==1 and nearest then
    nearest.borrow={ring=i,row=r,x=x,pitch=note}
    self.on=true
  end
end
function H:turn(i,d)
  self:map()
  local v=self.voices[i]
  if pinned(v) then return end
  self.on=true
  if params:get("hi_grid")==4 then
    self:push(i,d)
    if #self.changes>0 then self:arrange() end
    return
  end
  self:place(v,T.clamp((v.at or self:index(v.pitch))+d/params:get("hi_width"),1,#self.notes))
  self:project(v)
  v.settle=0.16
  v.slide=nil
end
function H:grid_pitch(i,r,x)
  if params:get("hi_grid")~=2 and params:get("hi_keys")==1 then
    local y=(i-1)*self.rows+r
    return 60+(x-7)+5*(2*self.rows+1-y)
  end
  return self:range()+(r-1)*16+x-1
end
function H:pad(i,r,x,z)
  self:map()
  local v=self.voices[i]
  local mode=params:get("hi_grid")
  if mode==4 then return self:map_pad(x,(i-1)*self.rows+r,z) end
  if mode==3 and i==4 and r>=self.rows-1 then return self:chord_pad(r,x,z) end
  local note=self:grid_pitch(i,r,x)
  if mode==3 and (z==0 or not self.shift) then return self:borrow(i,r,x,z,note) end
  if mode==1 and (z==0 or not self.shift) then
    if not engine.melody then self:notice("restart for voice 5"); return end
    -- Many keys can play the same pitch. Release just the one that was lifted.
    for k=#self.keys,1,-1 do
      local key=self.keys[k]
      if key.ring==i and key.row==r and key.x==x then table.remove(self.keys,k) end
    end
    if z==1 then self.keys[#self.keys+1]={ring=i,row=r,x=x,pitch=note} end
    return
  end
  if z==1 then
    self.on=true
    if self.shift then
      local low,high=self:range()
      while note<low do note=note+12 end
      while note>high do note=note-12 end
      v.lock=not(v.lock and v.pitch==note)
      v.pitch=note
      v.at=nil
      v.held={}
      v.borrow=nil
      if mode==3 then self:arrange() end
    elseif not v.lock then
      v.at=nil
      for j=#v.held,1,-1 do if v.held[j]==note then table.remove(v.held,j) end end
      v.held[#v.held+1]=note
      v.pitch=note
    end
  else
    for j=#v.held,1,-1 do if v.held[j]==note then table.remove(v.held,j) end end
    if #v.held>0 then v.pitch=v.held[#v.held] end
  end
end
function H:release()
  self.keys,self.changes={},{}
  for _,v in ipairs(self.voices) do
    v.held={}
    v.offset,v.shifted,v.borrow=nil,nil,nil
  end
end
function H:action()
  self.on=not self.on
  if not self.on then self:release() end
end
function H:tick(dt)
  self:map()
  -- Send the restored stops once the engine has allocated its voices.
  if self.tone_dirty then
    self.tone_dirty=false
    local organ=params:get("hi_sound")==2
    if engine.hingePipes then
      engine.hingePipes(organ and 1 or 0,params:get("hi_bass")/100,params:get("hi_pipes")/100)
    elseif organ then
      self:notice("restart for organ",2)
    end
  end
  local glide=params:get("hi_glide")/1000
  local smooth=params:get("hi_settle")==2
  local drift=params:get("hi_drift")/100
  local tone=params:get("hi_warm")/100
  local mapped=params:get("hi_grid")==4
  for _,v in ipairs(self.voices) do
    -- Snap keeps the original synth lag. In glide mode the arc itself
    -- traces the slide, so only smooth the tiny steps between ticks.
    v.lag=(smooth and v.at) and math.min(glide,0.012) or glide
    if v.at then
      v.settle=v.settle-dt
      if v.settle<=0 and not smooth then
        v.pitch=self.notes[T.round(v.at)]
        v.at,v.slide=nil,nil
      elseif v.settle<=0 then
        if not v.slide then v.slide={from=v.at,to=T.round(v.at),progress=0} end
        local s=v.slide
        s.progress=math.min(1,s.progress+math.min(dt,-v.settle)/glide)
        self:place(v,s.from+(s.to-s.from)*s.progress)
        if s.progress==1 or s.from==s.to then v.at,v.slide=nil,nil end
      end
    end
  end
  if mapped then
    -- Two fingers may have different release times. A snap must never
    -- cross a neighbouring voice that has already come to rest.
    local clamped=false
    for i=1,4 do
      local v=self.voices[i]
      if not v.lock then
        local b=self.group[i]
        local lo=i==b.first and b.lo or self.voices[i-1].pitch
        local hi=i==b.last and b.hi or math.max(lo,self.voices[i+1].pitch)
        if v.pitch<lo or v.pitch>hi then
          v.pitch=T.clamp(v.pitch,lo,hi)
          v.at,v.slide=nil,nil
          clamped=true
        end
      end
    end
    if clamped then self:preview() end
    if #self.changes>0 then self:arrange() end
  end
  for i,v in ipairs(self.voices) do
    local lag=v.lag
    if not mapped then self:project(v) end
    local pitch=heard(v)
    local amp=self.on and 1 or 0
    local rounded=T.round(pitch*1000)
    if rounded~=v.sent_pitch or amp~=v.sent_amp or lag~=v.sent_lag
        or drift~=v.sent_drift or tone~=v.sent_tone then
      engine.bend(i,T.hz(pitch),amp,lag,drift,tone)
      v.sent_pitch,v.sent_amp,v.sent_lag,v.sent_drift,v.sent_tone=rounded,amp,lag,drift,tone
    end
  end
  local lead=self.keys[#self.keys]
  if lead then
    local level=params:get("hi_lead")/80
    if lead.pitch~=self.last_lead or level~=self.lead_level or glide~=self.lead_glide
        or drift~=self.lead_drift or tone~=self.lead_tone then
      -- A fresh attack starts on pitch. Overlapping keys glide legato.
      engine.melody(T.hz(lead.pitch),level,self.last_lead and glide or 0.005,drift,tone)
      self.last_lead,self.lead_level,self.lead_glide=lead.pitch,level,glide
      self.lead_drift,self.lead_tone=drift,tone
    end
  elseif self.last_lead then
    engine.melody(T.hz(self.last_lead),0,0.005,drift,tone)
    self.last_lead=nil
  end
  if mapped and self.pending then self:refresh_preview() end
end
-- Compute the occupied pitch classes once per ring or row group.
function H:chord_mask(except)
  local mask=0
  for j,v in ipairs(self.voices) do
    if j~=except then mask=mask | bit[T.round(heard(v))] end
  end
  return mask
end
function H:draw_map(g,y)
  self:build_field()
  local mid=2*self.rows
  local chord=y+self.rows==2*mid and self:chord_mask()
  for row=y+1,y+self.rows do
    for x=1,16 do
      local light=0
      if row==2*mid then
        if x>=13 then
          light=self.voices[x-12].lock and 15 or 5
        elseif x<12 then
          local degree=(x-quick_home)%self.degrees
          local p=(self.root+scales[params:get("hi_scale")][degree+2])%12
          light=x==quick_home and 12 or ((chord & bit[p])~=0 and 7 or 2)
          for k,h in ipairs(self.changes) do
            if h.x==x then light=k==#self.changes and 15 or 12 end
          end
        end
      else
        local c=self.field[row][x]
        if c then light=c.light or 15 end
        if x==8 and row==mid then
          light=T.round(8+5*math.cos(util.time()*math.pi))
        end
        if row==self.my and x==self.mx then light=15 end
      end
      g:led(x,row,light)
    end
  end
end
function H:draw_grid(g,i,y)
  self:map()
  local v=self.voices[i]
  local mode=params:get("hi_grid")
  if mode==4 then return self:draw_map(g,y) end
  local chord=self:chord_mask(mode==2 and i)
  for r=1,self.rows do
    for x=1,16 do
      local p=self:grid_pitch(i,r,x)
      local light=self.allowed[p%12] and 2 or 0
      if p%12==self.root then light=4 end
      if mode==3 and i==4 and r>=self.rows-1 then
        local parallel=r==self.rows
        light=0
        if parallel and x>=13 then
          light=self.voices[x-12].lock and 15 or 4
        elseif x<=self.degrees then
          light=(parallel and 7 or 4)+(x==1 and 3 or 0)
          for k,h in ipairs(self.changes) do
            if h.x==x and h.parallel==parallel then light=k==#self.changes and 15 or 11 end
          end
        end
      elseif mode~=2 then
        if (chord & bit[p])~=0 then light=9 end
        if v.lock and T.round(v.pitch)==p then light=12 end
      else
        if (chord & bit[p])~=0 then light=6 end
        if T.round(v.pitch)==p then light=pinned(v) and 15 or 11 end
      end
      g:led(x,y+r,light)
    end
  end
  for _,voice in ipairs(self.voices) do
    local h=voice.borrow
    if h and h.ring==i then g:led(h.x,y+h.row,15) end
  end
  for k,key in ipairs(self.keys) do
    if key.ring==i then
      g:led(key.x,y+key.row,k==#self.keys and 15 or 12)
    end
  end
end
function H:draw_arc(a,i)
  self:map()
  local v=self.voices[i]
  local low,high=self:range()
  local pitch=heard(v)
  local glow=params:get("hi_glow")==2 and T.round(7*(pitch-low)/(high-low)) or 0
  if glow>0 then
    for j=0,63 do T.led(a,i,j,glow) end
  end
  local chord=self:chord_mask(i)
  -- One octave per circle. Destinations occupied by another voice glow.
  for p=0,11 do
    local light=self.allowed[p] and glow+3 or glow
    if p==self.root then light=glow+5 end
    if (chord & bit[p])~=0 then light=9+T.round(glow/2) end
    T.led(a,i,p*64/12,light)
  end
  local h=pitch*64/12
  if pinned(v) or v.borrow then T.led(a,i,h-2,13); T.led(a,i,h+2,13) end
  -- Fade between adjacent LEDs so even a sub-semitone release is visible.
  local p=floor(h)
  for j=-1,2 do
    local light=T.clamp(2-abs(p+j-h),0,1)
    if light>0 then T.led(a,i,p+j,glow+(15-glow)*light) end
  end
end
function H:status()
  local lead=self.keys[#self.keys]
  local title=self.on and params:string("hi_root").." "..params:string("hi_scale") or "muted"
  local change=self.changes[#self.changes]
  if params:get("hi_grid")==4 and self.on and self.mx then
    if change then return title..string.format("  hold %+d",change.x-quick_home) end
    if self.pending then
      local n=self.home
      local l=identify(bit[n[1]] | bit[n[2]] | bit[n[3]] | bit[n[4]],n[1])
      return (l and l.name or "shape").."  home"
    end
    local selected=self.field and self.field[self.my][self.mx]
    if not selected then return title end
    return selected.title..(selected.common==4 and "  home" or "  "..selected.common.." same")
  end
  if change then return title..(change.parallel and "  par " or "  near ")..change.x end
  if lead then return (self.on and title.."  " or "").."5 "..T.note(lead.pitch) end
  return title
end
function H:screen()
  self:map()
  local lo,hi=self:range()
  for i,v in ipairs(self.voices) do
    local y=20+(i-1)*13
    T.txt(1,y,i,self.focus==i and 15 or 5)
    local pitch=heard(v)
    T.txt(11,y,T.note(pitch),self.on and 15 or 7)
    if pinned(v) then T.box(30,y-5,3,5,15) end
    local chord=self:chord_mask(i)
    for n=lo,hi do
      if self.allowed[n%12] then
        local x=37+(n-lo)*88/(hi-lo)
        T.pixel(x,y-3,(chord & bit[n])~=0 and 9 or 3)
      end
    end
    if pitch~=v.pitch then T.box(T.round(37+(v.pitch-lo)*88/(hi-lo))-1,y-4,3,3,7) end
    local x=T.round(37+(pitch-lo)*88/(hi-lo))
    T.box(x-1,y-6,3,7,15)
  end
end
function H:export()
  local data=T.array(4,function(i)
    local v=self.voices[i]
    return {pitch=v.at and self.notes[T.round(v.at)] or T.round(v.pitch),lock=v.lock}
  end)
  data.has_chords=true
  data.has_organ=true
  data.has_map=true
  if params:get("hi_grid")==4 and self.home then
    data.neighbors={home=self.home,x=self.mx,y=self.my,key=self.key}
  end
  return data
end
function H:restore(d)
  -- Apply new defaults once, then respect saved sound and grid choices.
  if not d.has_organ then params:set("hi_sound",2) end
  if not d.has_map then params:set("hi_grid",4) end
  if params:get("hi_grid")==4 then self.saved_map=d.neighbors end
  for i,v in ipairs(self.voices) do
    if d[i] then v.pitch,v.lock=d[i].pitch,d[i].lock end
  end
end

return T.bind(H)
