local S={}
function S.handle(id,kind,data,ctx)
 local d=ctx.findDevice(id)
 if not d or not ctx.authorized(id) then ctx.send(id,"social_reply",{ok=false,message="Device is not authorized."}); return end
 local db=ctx.db
 db.social=type(db.social)=="table" and db.social or {posts={},nextId=0}
 local social=db.social
 social.posts=social.posts or {}; social.nextId=tonumber(social.nextId) or 0
 local function reply(ok,msg,extra)
  local p={ok=ok==true,message=tostring(msg or "")}
  if extra then for k,v in pairs(extra) do p[k]=v end end
  ctx.send(id,"social_reply",p)
 end
 local function feed(offset,limit)
  offset=math.max(0,tonumber(offset) or 0)
  limit=math.max(1,math.min(50,tonumber(limit) or 25))
  local out={}
  local last=#social.posts-offset
  local first=math.max(1,last-limit+1)
  for i=last,first,-1 do
   local p=social.posts[i]
   if p then
    out[#out+1]={id=p.id,author=p.author,authorId=p.authorId,text=p.text,image=p.image,drawing=p.drawing,stamp=p.stamp,likes=p.likes or 0,liked=type(p.likedBy)=="table" and p.likedBy[tostring(id)]==true or false}
   end
  end
  return out,offset+#out<#social.posts
 end
 if kind=="social_sync" then
  local posts,more=feed(data.offset,data.limit); reply(true,"Feed updated.",{posts=posts,hasMore=more,name=d.name})
 elseif kind=="social_post" then
  local text=tostring(data.text or ""):gsub("[%c]"," "):sub(1,1000)
  local image=type(data.image)=="string" and data.image:sub(1,64) or nil
  local drawing=type(data.drawing)=="string" and data.drawing:match("^[0-9A-Fa-f]+$") and data.drawing:sub(1,48) or nil
  if #text==0 and not image and not drawing then reply(false,"Write something or choose an image."); return end
  social.nextId=social.nextId+1
  social.posts[#social.posts+1]={id=social.nextId,author=d.name,authorId=id,text=text,image=image,drawing=drawing,stamp=os.epoch("utc"),likes=0,likedBy={}}
  while #social.posts>5000 do table.remove(social.posts,1) end
  ctx.save()
  local posts,more=feed(0,25); reply(true,"Your post is published.",{posts=posts,hasMore=more})
 elseif kind=="social_like" then
  local target=tonumber(data.id)
  for _,p in ipairs(social.posts) do
   if p.id==target then
    p.likedBy=p.likedBy or {}
    local key=tostring(id)
    if p.likedBy[key] then p.likedBy[key]=nil; p.likes=math.max(0,(p.likes or 0)-1)
    else p.likedBy[key]=true; p.likes=(p.likes or 0)+1 end
    ctx.save(); local posts,more=feed(0,25); reply(true,"Reaction updated.",{posts=posts,hasMore=more}); return
   end
  end
  reply(false,"Post not found.")
 elseif kind=="social_delete" then
  local target=tonumber(data.id)
  for i,p in ipairs(social.posts) do
   if p.id==target and p.authorId==id then table.remove(social.posts,i); ctx.save(); reply(true,"Post deleted.",{posts=feed()}); return end
  end
  reply(false,"You can only delete your own posts.")
 end
end
return S
