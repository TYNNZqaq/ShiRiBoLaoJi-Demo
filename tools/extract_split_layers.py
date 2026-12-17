"""Extract plan 29 records directly from RGB8 PSD files. Run at project root."""
from pathlib import Path
import io, struct, re, json, zlib

root = Path("assets/visual_polish/split_layers")
source = Path("场景拆分图层/场景拆分图层/场景拆分psd")


def plane(raw,w,h):
    mode = int.from_bytes(raw[:2],"big")
    data = raw[2:]
    if mode == 1:
        i = h*2
        result = bytearray()
        while i<len(data):
            n = data[i]
            i += 1
            if n<128:
                result.extend(data[i:i+n+1])
                i += n+1
            elif n>128:
                result.extend(data[i:i+1]*(257-n))
                i += 1
        data = result
    elif mode in (2,3):
        data = bytearray(zlib.decompress(data))
        if mode==3:
            for y in range(0,w*h,w):
                for i in range(y+1,y+w):
                    data[i] = (data[i]+data[i-1])%256
    else:
        assert mode==0
    assert len(data)==w*h
    return data


def read(path,wanted):
    f = io.BytesIO(path.read_bytes())
    def get(fmt):
        return struct.unpack(">"+fmt,f.read(struct.calcsize(">"+fmt)))
    assert f.read(6)==b"8BPS\0\1"
    f.seek(14)
    h,w,depth,color = get("IIHH")
    assert (depth,color)==(8,3)
    for _ in range(2):
        f.seek(get("I")[0],1)
    records = []
    for _ in range(abs(get("IIh")[2])):
        t,l,b,r,n = get("iiiiH")
        records.append(((l,t,r,b),[get("hI") for _ in range(n)]))
        f.seek(12,1)
        f.seek(get("I")[0],1)
    layers = {}
    for i,(box,channels) in enumerate(records):
        l,t,r,b = box
        if i in wanted:
            buf = bytearray(b"\xff"*((r-l)*(b-t)*4))
            layers[i] = box,buf
        for c,size in channels:
            raw = f.read(size)
            if i in wanted and c in (-1,0,1,2):
                buf[c%4::4] = plane(raw,r-l,b-t)
    return layers,(w/3024,h/1296)


def export(path,rect,layers,indices,scale):
    x,y,w,h = rect
    sx,sy = scale
    buf = bytearray(w*h*4)
    for idx in sorted(indices):
        (l,t,r,b),data = layers[idx]
        for j in range(h):
            v = (y+j+.5)*sy-.5-t
            if not 0<=round(v)<b-t:
                continue
            for i in range(w):
                u = (x+i+.5)*sx-.5-l
                if not 0<=round(u)<r-l:
                    continue
                k = (j*w+i)*4
                a = (round(v)*(r-l)+round(u))*4
                p = data[a:a+4]
                if sx!=1:
                    sums = [0.]*4
                    for yy in (int(v),int(v)+1):
                        for xx in (int(u),int(u)+1):
                            q = (min(yy,b-t-1)*(r-l)+min(xx,r-l-1))*4
                            weight = (1-abs(xx-max(0,u)))*(1-abs(yy-max(0,v)))*data[q+3]
                            for c in range(3):
                                sums[c] += data[q+c]*weight
                            sums[3] += weight
                    if sums[3]:
                        p = bytearray([round(s/sums[3]) for s in sums[:3]]+[round(sums[3])])
                if idx==0:
                    edge = min(i if x else 6,j if y else 6,w-i-1 if x+w<3024 else 6,h-j-1 if y+h<1296 else 6,6)
                    p[3] = round(p[3]*edge/6)
                if buf[k+3] and p[3]<255:
                    a = p[3]/255
                    d = buf[k+3]/255*(1-a)
                    for c in range(3):
                        p[c] = round((p[c]*a+buf[k+c]*d)/(a+d))
                    p[3] = round((a+d)*255)
                buf[k:k+4] = p
    assert min(w,h)>16 and any(buf[3::4]), (path,rect)
    def chunk(tag,data):
        return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data))
    raw = b"".join(b"\0"+buf[i:i+4*w] for i in range(0,len(buf),4*w))
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_bytes(b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,6,0,0,0))+chunk(b"IDAT",zlib.compress(raw))+chunk(b"IEND",b""))
    assert path.is_file()
    return "res://"+path.as_posix()


def main():
    scenes,names = {},{}
    for line in next(Path("CodexPlan").glob("29_*.md")).read_text("utf-8-sig").splitlines():
        if not line.startswith("| ") or "白天.psd [" not in line:
            continue
        cells = line.split("|")
        scene = cells[1].split(chr(96))[1]
        part = cells[2].strip(" "+chr(96))
        mode = "sway" if "sway" in line else "crt_glow" if "crt_glow" in line else "depth"
        e = dict(id=part,mode=mode)
        scenes.setdefault(scene,[]).append(e)
        names[scene] = re.search(r"(\w+)白天.psd",line)[1]
        if mode=="sway":
            amp,freq = re.search(r"amp=([\d.]+)px, freq=([\d.]+)",line).groups()
            e.update(amp=float(amp),freq=float(freq),anchor=int("底锚" in line))
        for j,key in enumerate(("day","night")):
            cell = cells[3+j*2 if mode=="depth" else 4+j]
            e[key+"_indices"] = list(map(int,re.findall(r"\[(\d\d)\]",cell)))
            e[key+"_z"] = int(re.search(r"/ .(\d+)",cells[4+j*2])[1] if mode=="depth" else re.search(r"z=(-?\d+)",line)[1])
    for scene,part,d,n,title in [
        ("StreetResidentialA","a_entry_door",5,1,"单元门"),
        ("StreetResidentialA","a_notice_poster",4,2,"公告栏"),
        ("StairwellA","st_green_door",4,4,"防盗门"),
        ("StairwellA","st_stairs",3,3,"楼梯")]:
        scenes[scene].append(dict(id=part,mode="highlight",day_indices=[d],night_indices=[n],day_z=-81,night_z=-81,hotspot_match=title))
    assert sum(map(len,scenes.values()))==36
    for scene,entries in scenes.items():
        for key,period in (("day","白天"),("night","夜晚")):
            path = source/(names[scene]+period+".psd")
            wanted = {i for e in entries for i in e[key+"_indices"]}
            if any(e["mode"]=="sway" for e in entries):
                wanted.add(0)
            layers,scale = read(path,wanted)
            for e in entries:
                indices = e[key+"_indices"]
                boxes = [layers[i][0] for i in indices]
                l,t,r,b = [round(fn(v)/scale[i%2]) for i,(fn,v) in enumerate(zip((min,min,max,max),zip(*boxes)))]
                if e["id"]=="zy_grocery_counter" and key=="night":
                    t = max(t,800)
                rect = [l,t,r-l,b-t]
                print(path.stem,e["id"],indices,rect,flush=True)
                folder = root/re.sub(r"(?<!^)([A-Z])",r"_\1",scene).lower()
                e[key+"_psd"] = path.name
                e[key+"_rect"] = rect
                e[key] = export(folder/(e["id"]+"_"+key+".png"),rect,layers,indices,scale)
                if e["mode"]=="sway":
                    x,y = max(0,l-8),max(0,t-8)
                    bg = [x,y,min(3024,r+8)-x,min(1296,b+8)-y]
                    e[key+"_clean_rect"] = bg
                    e[key+"_clean"] = export(folder/(e["id"]+"_clean_bg_"+key+".png"),bg,layers,[0],scale)
    (root/"split_manifest.json").write_text(json.dumps(scenes,ensure_ascii=False,indent=2),encoding="utf-8")


if __name__=="__main__":
    main()
