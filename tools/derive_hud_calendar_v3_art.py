"""Pinned cloud sources -> chroma key -> RGBA8 normalization -> textured stamps.
Requires Pillow. Only writes the new calendar directory and isolated production root.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
import hashlib, json, math, shutil

ROOT=Path(__file__).resolve().parents[1]
Q=ROOT/'日历与图层修复'
DEST=ROOT/'assets/ui/hud_calendar_v3'
SOURCES=[
('7f6fe4c4c180811e6f22b1904a3aef6799a5d4f8b389b7edcdcd5e27f4cc97cb','job-fbdaf1ff-b107-4082-b8b8-75e8ebc780f7-image-0.png'),
('c4cb3a35eb046c26356656c237f4ef8010b18a9b8730f0cc9e571917055e3f19','job-8e4996c3-8ccc-4202-b99d-7b2cf60fcbf9-image-0.png'),
('015e60fc9b04f7ca5a4ab3c57a96feca1130cfc5ca3be88ea5c9d56cb482592b','job-2f36d152-1b49-4410-a9b5-a0ffb4b77fa6-image-0.png'),
('ee2695fb6f36021cdf787d8d7357cd6a58dc7e2d946586397cc119064c7c49dc','job-f4aef87c-0bce-48cc-975e-73c49e3a7414-image-0.png')]
PROMPT='正交俯视1990年代中国老厂台历撕页牌，368:138比例，纯品红背景去背。顶部氧化暗红烤漆铁压条和双黄铜铆钉。厚实不透明暖米黄旧纸叠EAE0CA到DFD1B5，极细暗红双线印框，真实撕纸毛边，柔和投影。空白无任何文字数字符号。写实手账风细腻纸纤维划痕，禁止现代扁平UI和荧光色。'
def clean(im):
    data=[]
    for r,g,b,a in im.convert('RGBA').get_flattened_data():
        data.append((0,0,0,0) if a==0 or (r>90 and r>g*1.5 and b>g*1.3) else (r,g,b,a))
    im.putdata(data)
    return im
def save(im,name):
    im=clean(im)
    for directory in [DEST,Q/'成品/ui/hud_calendar_v3']:
        directory.mkdir(parents=True,exist_ok=True)
        im.save(directory/(name+'.png'))
def main():
    original=Q/'原图'; original.mkdir(parents=True,exist_ok=True)
    records=[]
    for i,(folder,file) in enumerate(SOURCES):
        p=original/f'calendar_candidate_{i+1}.png'
        if not p.exists():
            shutil.copyfile(Path.home()/'.magiclomix/studio/artstudio/assets/ai-generated'/folder/file,p)
        records.append({'candidate':i+1,'source':folder+'/'+file,'sha256':hashlib.sha256(p.read_bytes()).hexdigest()})
    raw=Image.open(original/'calendar_candidate_1.png').convert('RGBA')
    # The exact selected candidate is pinned above; magenta is only exterior backing.
    alpha=Image.new('L',raw.size)
    alpha.putdata([0 if r>90 and r>g*1.5 and b>g*1.3 else 255 for r,g,b,a in raw.get_flattened_data()])
    raw.putalpha(alpha)
    crop=raw.crop(alpha.getbbox())
    # Independently fit the metal and paper bands so metal stays 28px high.
    board=Image.new('RGBA',(368,138))
    split=108
    metal=crop.crop((0,0,crop.width,split)).resize((356,28),Image.Resampling.LANCZOS)
    paper=crop.crop((0,split,crop.width,crop.height)).resize((356,98),Image.Resampling.LANCZOS)
    board.alpha_composite(metal,(6,4)); board.alpha_composite(paper,(6,32))
    # Solid paper body: no translucent rectangular extraction artifact.
    for y in range(33,123):
        for x in range(18,350):
            r,g,b,a=board.getpixel((x,y)); board.putpixel((x,y),(r,g,b,255))
    shadow=Image.new('RGBA',board.size,(30,20,12,0))
    shadow.putalpha(board.getchannel('A').filter(ImageFilter.GaussianBlur(2)).point(lambda a:int(a*.26)))
    shadow.alpha_composite(board); board=shadow
    d=ImageDraw.Draw(board); d.line((25,64,343,64),fill=(166,125,103,255),width=1)
    save(board,'cal_tear_board_hd')
    # Supersampled physical ink impressions; grain sampled from the pinned old paper.
    for state in ['past','current','future_day','future_night','play_mark']:
        im=Image.new('RGBA',(152,104)); d=ImageDraw.Draw(im)
        ink=(111,88,61,160) if state!='future_night' else (65,69,73,190)
        if state!='play_mark':
            d.rectangle((15,19,130,86),outline=ink,width=3)
            d.line((18,89,131,89),fill=(255,243,212,135),width=2)
        if state=='past':
            for k in range(3): d.line((25+k*3,78,118+k*3,25),fill=(76,67,53,135-k*22),width=2)
        if state=='current':
            pts=[(76+63*math.cos(t)*(.99+.025*math.sin(5*t)),53+43*math.sin(t)) for t in [i*math.tau/160 for i in range(166)]]
            d.line(pts,fill=(139,48,34,225),width=7)
            d.line([(x+2,y+2) for x,y in pts],fill=(166,62,37,100),width=2)
        if state=='future_night':
            d.arc((101,26,122,49),55,300,fill=(65,69,73,160),width=4)
        if state=='play_mark':
            pts=[(126+13*math.cos(-math.pi/2+i*math.pi/5)*(1 if i%2==0 else .45),17+13*math.sin(-math.pi/2+i*math.pi/5)*(1 if i%2==0 else .45)) for i in range(10)]
            d.polygon(pts,fill=(160,107,45,220))
        # Material-driven irregular ink transfer, fixed coordinates, no random state.
        for y in range(104):
            for x in range(152):
                r,g,b,a=im.getpixel((x,y))
                grain=sum(board.getpixel((24+x*2%300,38+y%78))[:3])/765
                im.putpixel((x,y),(r,g,b,int(a*(.72+.28*grain))))
        save(im.resize((76,52),Image.Resampling.LANCZOS),'slot_stamp_'+state)
    prompts={'model':'seedream-5.0-pro','image_size':'2K','count':4,'prompt':PROMPT,'selected_candidate':1,'selection_reason':'空白纸面、双铆钉、干净平视边缘；按纸张/铁夹分带规范化。','run_id':'dc882228-8679-41b7-8470-b7367dcc6f8f','recipe':'workflows/tendayshrike-calendar-v3/workflow.artflow.json','sources':records,'stamp_prompts':{s:'旧纸铅印/朱砂手绘实体手账印记：'+s+'，无文字、透明背景、无荧光色' for s in ['past','current','future_day','future_night','play_mark']}}
    (Q/'工作流/prompts-and-provenance.json').write_text(json.dumps(prompts,ensure_ascii=False,indent=2),encoding='utf8')
    print('Calendar RGBA8 board and five supersampled stamps derived')
if __name__=='__main__': main()
