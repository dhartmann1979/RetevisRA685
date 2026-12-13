# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Die N8schicht
# Aufruf: python3 render.py <N8-GD-73>/firmware/n8/font.py <Ausgabeordner>
# Renders 128x64 LCD mockups for the RA685 DualWatch display (N8 style, GD-73 5x7 font)
import ast, re, sys
from PIL import Image, ImageDraw
src = open(sys.argv[1]).read()
body = src[src.index('G = {')+4: src.index('\ndef cols')]
body = body.replace('["00000"]*7', '["00000","00000","00000","00000","00000","00000","00000"]')
G = ast.literal_eval(body)
MAP = {'ä':'\x10','ö':'\x11','ü':'\x12','Ä':'\x01','Ö':'\x02','Ü':'\x03','→':'\x13','♪':'\x14'}
W,H = 128,64
class LCD:
    def __init__(s): s.p=[[0]*W for _ in range(H)]
    def px(s,x,y,v=1):
        if 0<=x<W and 0<=y<H: s.p[y][x]=v
    def fill(s,x0,y0,x1,y1,v=1):
        for y in range(y0,y1+1):
            for x in range(x0,x1+1): s.px(x,y,v)
    def rect(s,x0,y0,x1,y1,v=1):
        for x in range(x0,x1+1): s.px(x,y0,v); s.px(x,y1,v)
        for y in range(y0,y1+1): s.px(x0,y,v); s.px(x1,y,v)
    def hdots(s,x0,x1,y):
        for x in range(x0,x1+1,2): s.px(x,y)
    def text(s,x,y,t,v=1,sc=1,sp=1):
        for ch in t:
            g=G.get(MAP.get(ch,ch),G['?'])
            for r in range(7):
                for c in range(5):
                    if g[r][c]=='1':
                        for dy in range(sc):
                            for dx in range(sc): s.px(x+c*sc+dx,y+r*sc+dy,v)
            x+=5*sc+sp*sc
        return x
    def tw(s,t,sc=1,sp=1): return len(t)*(5+sp)*sc-sp*sc
    def pill(s,x,y,t):  # inverse label, 9 px high
        w=s.tw(t); s.fill(x,y,x+w+3,y+8); s.text(x+2,y+1,t,0)
        return x+w+4
    def opill(s,x,y,t):
        w=s.tw(t); s.rect(x,y,x+w+3,y+8); s.text(x+2,y+1,t)
        return x+w+4
    def save(s,path,scale=4,bezel=6):
        bg=(194,204,182); fg=(26,32,28); frame=(20,24,22)
        im=Image.new('RGB',(W*scale+2*bezel,H*scale+2*bezel),frame)
        d=ImageDraw.Draw(im)
        d.rectangle([bezel,bezel,bezel+W*scale-1,bezel+H*scale-1],fill=bg)
        for y in range(H):
            for x in range(W):
                if s.p[y][x]:
                    X=bezel+x*scale; Y=bezel+y*scale
                    d.rectangle([X,Y,X+scale-1,Y+scale-1],fill=fg)
        im.save(path)

def status(l,left,right='59%'):
    l.fill(0,0,127,8)
    x=1
    for i,t in enumerate(left):
        if i==0:
            w=l.tw(t); l.fill(x,0,x+w+3,8,0); l.text(x+2,1,t,1); x+=w+6
        else:
            x=l.text(x,1,t,0)+4
    # battery + percent right
    l.text(127-6-l.tw(right)-3,1,right,0)
    l.rect(121,1,126,7,0); l.fill(122,2,125,6,0) if False else None
    l.rect(122,2,125,7,0); l.fill(123,1,124,1,0)

def smeter(l,x,y,lvl,n=6):
    for i in range(n):
        h=2+i
        if i<lvl: l.fill(x+i*3,y+8-h,x+i*3+1,y+7)
        else: l.px(x+i*3,y+7); l.px(x+i*3+1,y+7)

def pane(l,y,letter,sel,num,name,freq,tags,state=None,lvl=0,dim=False):
    # letter tab
    if sel: l.fill(0,y-1,9,y+21); l.text(3,y+7,letter,0)
    else: l.rect(0,y-1,9,y+21); l.text(3,y+7,letter,1)
    x=l.text(13,y,num+' ',1); l.text(x,y,name)
    # tags right on first line
    tx=127
    for t in reversed(tags):
        tx-=l.tw(t)+4; l.opill(tx,y-1,t) if False else l.text(tx,y,t); tx-=2
    l.text(13,y+8,freq,1,2,1)
    if state=='RX':
        l.pill(103,y+10,'RX'); smeter(l,103,y+12+8,lvl) if False else None
    if state=='TX': l.pill(103,y+10,'TX')
    if state=='RXS':
        l.pill(103,y+9,'RX')
    return

def footer(l,items):
    x=0
    for i,t in enumerate(items):
        if t.startswith('!'):
            w=l.tw(t[1:]); l.fill(x,57,x+w+3,63); l.text(x+2,57,t[1:],0); x+=w+7
        elif t.startswith('>'):
            l.text(127-l.tw(t[1:]),57,t[1:])
        else: x=l.text(x,57,t)+5

out=sys.argv[2]
# 1 DualWatch bereit, A gewählt
l=LCD(); status(l,['DW','FM','AFU'],'72%')
pane(l,10,'A',True,'1','ANRUF 2M','145.500',['H'])
l.hdots(12,127,32)
pane(l,35,'B',False,'7','DB0XYZ','439.075',['L'])
footer(l,['!MENU','A/B','>DW AUS'])
l.save(out+'/lcd_dual_bereit.png')

# 2 Empfang auf B
l=LCD(); status(l,['EMPFANG B','FM','AFU'],'71%')
pane(l,10,'A',True,'1','ANRUF 2M','145.500',['H'])
l.hdots(12,127,32)
pane(l,35,'B',False,'7','DB0XYZ','439.075',['L'])
l.fill(100,44,127,52,0); l.pill(103,44,'RX')
smeter(l,10,0,0) if False else None
# S-meter row in footer area
l.fill(0,57,127,63,0)
l.text(0,57,'S'); 
for i in range(10):
    if i<7: l.fill(8+i*6,57,8+i*6+4,63)
    else: l.rect(8+i*6,57,8+i*6+4,63)
l.text(70,57,'S7')
l.text(127-l.tw('-89dBm'),57,'-89dBm')
l.save(out+'/lcd_dual_rx_b.png')

# 3 Senden auf A
l=LCD(); status(l,['SENDEN A','FM','AFU'],'70%')
pane(l,10,'A',True,'1','ANRUF 2M','145.500',['5W'])
l.fill(101,20,127,28,0); l.pill(103,20,'TX')
l.hdots(12,127,32)
pane(l,35,'B',False,'7','DB0XYZ','439.075',['L'])
l.fill(0,57,127,63,0)
l.text(0,57,'TOT'); 
l.rect(22,57,100,63); l.fill(23,58,40,62)
l.text(104,57,'164s')
l.save(out+'/lcd_dual_tx_a.png')

# 4 Rückruf-Fenster (PTT folgt B)
l=LCD(); status(l,['DW','FM','AFU'],'69%')
pane(l,10,'A',True,'1','ANRUF 2M','145.500',['H'])
l.hdots(12,127,32)
pane(l,35,'B',False,'7','DB0XYZ','439.075',['L'])
l.rect(0,34,9,56)
l.fill(101,44,127,52,0); l.opill(102,44,'PTT')
l.fill(0,57,127,63,0)
w=l.tw('PTT→B'); l.fill(0,57,w+3,63); l.text(2,57,'PTT→B',0); l.text(w+8,57,'Rückruf 8s')
l.save(out+'/lcd_dual_rueckruf.png')

# 5 Einzelanzeige im GD-88/GD-73-Stil
l=LCD(); status(l,['EMPFANG','FM','AFU'],'59%')
l.text(0,11,'SIMPLEX 2M'); l.text(127-l.tw('1/16'),11,'1/16')
l.text(0,21,'1',1); l.text(8,19,'ANRUF 2M',1,2,1)
l.text(0,35,'→145.500')
x=127-l.tw('0.5W')-4; l.pill(x,34,'0.5W'); l.pill(x-l.tw('12.5K')-6,34,'12.5K')
l.fill(0,45,8,53); l.text(2,46,'S',0)
for i in range(12):
    if i<8: l.fill(12+i*7,47,12+i*7+5,53)
    else: l.rect(12+i*7,47,12+i*7+5,53)
l.text(100,46,'S9'); 
footer(l,['!MENU','Menü','>F1 DW'])
l.save(out+'/lcd_einzel.png')

# 6 Menü DualWatch
l=LCD(); status(l,['MENÜ','DUALWATCH'],'72%')
rows=[('DualWatch','EIN'),('Modus','WECHSEL'),('Priorität','A'),('PTT auf','GEWÄHLT'),('Rückruf','10s')]
for i,(k,v) in enumerate(rows):
    y=11+i*9
    if i==1:
        l.fill(0,y-1,121,y+7); l.text(2,y,k,0); l.text(119-l.tw(v),y,v,0)
    else:
        l.text(2,y,k); l.text(119-l.tw(v),y,v)
l.rect(124,10,127,54); l.fill(125,18,126,27)
footer(l,['!OK','Wählen','>BACK'])
l.save(out+'/lcd_menue_dw.png')

# 7 Kanal für B wählen
l=LCD(); status(l,['KANAL FÜR B'],'72%')
rows=[('ZONE','RELAIS DL'),('5 DB0ABC','438.650'),('6 DB0DEF','439.000'),('7 DB0XYZ','439.075'),('1 ANRUF 2M','A')]
for i,(k,v) in enumerate(rows):
    y=11+i*9
    if i==3:
        l.fill(0,y-1,127,y+7); l.text(2,y,k,0); l.text(126-l.tw(v),y,v,0)
    elif i==4:
        l.text(2,y,k); l.opill(126-l.tw(v)-3,y-1,v)
        for xx in range(0,90,2): l.px(xx,y+3,0)
    else:
        l.text(2,y,k); l.text(126-l.tw(v),y,v)
        if i==0: l.hdots(0,127,y+8)
footer(l,['!OK','Übernehmen','>BACK'])
l.save(out+'/lcd_pick_b.png')

# 8 B als VFO mit Eingabe
l=LCD(); status(l,['DW','FM','VFO'],'72%')
pane(l,10,'A',False,'1','ANRUF 2M','145.500',['H'])
l.hdots(12,127,32)
pane(l,35,'B',True,'','VFO','433.5',['12.5K'])
l.fill(13+5*12,43,13+5*12+9,56)
l.fill(13+12*6-1,44,13+12*6+9,57) if False else None
footer(l,['!*','Löschen','>#  Fertig'])
l.save(out+'/lcd_dual_vfo.png')
