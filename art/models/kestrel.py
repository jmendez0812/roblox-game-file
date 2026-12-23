"""Kestrel R. Run Blender in background with --python art/models/kestrel.py.
In the project axes, +Y is the nose and +X the passenger side. One unit = one stud.
"""
from pathlib import Path
import math
import sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

ART = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ART))
import kit as k
import bodywork as b
from models import wheels as w

OUT = ART / "vehicles" / "kestrel_r" / "source"
VIEWS = ART.parent / "build" / "Kestrel"
VIEWS.mkdir(exist_ok=True, parents=True)
OUT.mkdir(exist_ok=True, parents=True)
k.reset()
k.MATERIALS["Paint"] = ("#0D787B", .56, .19, 0)
k.MATERIALS["Leather"] = ("#934020", .01, .52, 0)
k.MATERIALS["Brake"] = ("#EB501B", .42, .27, 0)
k.MATERIALS["AlloyDark"] = ("#464A50", .88, .26, 0)
k.MATERIALS["Window"] = ("#334656", .08, .115, 0)
k.MATERIALS["Trim"] = ("#14161D", .18, .38, 0)
k.MATERIALS["Headlight"] = ("#CEF3FF", 0, .11, 4)
k.MATERIALS["Taillight"] = ("#FF2735", .05, .24, 2.5)
k.MATERIALS["Rubber"] = ("#1D1E22", 0, .57, 0)
k.MATERIALS["Chrome"] = ("#DAE1EA", .96, .14, 0)
k.MATERIALS["Carbon"] = ("#242732", .42, .29, 0)
R, TRACK = 1.255, 3.02
AXLES = (5.13, -5.12)
parts = []
def add(o):
    parts.append(o)
    return o

def line(name, path, radius, mat="Trim", sides=5, loop=False):
    return add(k.shade(b.tube(name, path, radius, mat, sides, loop), 55))

def block(name, center, size, mat="Trim", bevel=0):
    ranges = [(a-s/2, a+s/2) for a, s in zip(center, size)]
    return add(k.box(name, *ranges, mat, bevel, 1))

def cut(obj, cutter):
    b.cut(obj, cutter)

# Longitudinal control stations: front bow, track flare, crown and shoulder peak.
stations = [
    (8.05,.82,3.03,2.13,2.07),(7.96,.75,3.23,2.22,2.29),
    (7.58,.51,3.36,2.34,2.51),(6.82,.29,3.5,2.59,2.91),
    (5.68,.12,3.58,2.75,3.10),(5.02,.04,3.59,2.82,3.15),
    (4.12,0,3.48,2.91,3.09),(3.0,0,3.25,3.03,2.96),
    (1.65,0,3.13,3.12,2.90),(.05,0,3.11,3.15,2.91),
    (-1.56,0,3.2,3.17,3.0),(-2.96,0,3.47,3.19,3.21),
    (-4.34,0,3.65,3.18,3.43),(-5.22,0,3.66,3.12,3.48),
    (-6.18,-.15,3.57,3.06,3.36),(-7.03,-.24,3.46,3.07,3.19),
    (-7.77,-.42,3.36,3.21,3.18),(-8.02,-.48,3.25,3.23,3.11),
    (-8.08,-.54,3.09,3.08,3.0)]
def section(y,bow,width,crown,peak):
    waist = .18*math.exp(-((y+.2)/2.55)**2)
    hood = .17*math.exp(-((y-4.5)/2.8)**2)
    def at(x,h):
        return tuple(Vector((x*width, y-bow*x*x, h)))
    return [at(0,.49),at(.73,.49),at(.90,.52),at(.955,.74),
            at(.97,1.01),at(.94,1.36-waist),at(.978,1.84-waist),
            at(1,peak-.49),at(1,peak-.24),at(.965,peak-.08),at(.86,peak),
            at(.75,peak-.016),at(.57,crown-.07),at(.42,crown+hood*.35),
            at(.32,crown+hood),at(0,crown)]
master=b.shell("Falcon shoulder", [section(*row) for row in stations],
               {3:.35,5:.57,7:.56,10:.36,12:.45,14:.54},rows=3,levels=1)
surface=b.Surface(master)
body=k.copy(master,"Coachwork")
# Open wheel wells, tub and floor. Allow full negative travel at both axles.
for axle in AXLES:
    arch=b.arch(axle,R,1.59,2.08,steps=34)
    for s in [-1,1]:
        cut(body,k.prism("well",arch+[(axle-1.55,-1),(axle+1.55,-1)],"X",
                         *sorted((s*2.12,s*5)),"Trim"))
        edge=[]
        for y,z in arch:
            if z>.73:
                edge.append((s*surface.side(y,z),y,z))
        line("rolled arch", edge,.031,"Paint")
cut(body,k.box("passenger tub",(-2.22,2.22),(-3.38,2.19),(1.04,5),"Trim"))
block("carpet",(0,-.6,1.06),(4.35,5.52,.065))
# Recessed intakes, side blades, lamp pockets and swept rear valance.
def pocket(name,outline,front,depth,mat="Trim",rim=.028):
    face=surface.front if front else surface.rear
    sign=1 if front else -1
    poly=b.rounded(outline,.052,2)
    y=min(sign*face(x,z) for x,z in poly)-depth
    cut(body,k.prism(name,poly,"Y",*sorted((sign*y,sign*10)),mat))
    line(name+" bezel",[(x,face(x,z)+sign*.004,z) for x,z in poly],rim,"AlloyDark",5,True)
    return y

chin=[(-1.91,.78),(-1.55,1.52),(-.52,1.7),(0,1.56),(.52,1.7),(1.55,1.52),
      (1.91,.78),(1.3,.65),(-1.3,.65)]
pocket("throat",chin,True,.33)
for i in range(-8,9):
    x=i*.193
    h=1.55+.10*min(abs(x)*2,1)-max(0,abs(x)-.5)*.18
    line("radiator fin",[(x,7.86-x*x*.082,.72),(x*.95,7.9-x*x*.082,h)],.028,"AlloyDark",4)
for z in [.88,1.12,1.36]:
    line("radiator rail",[(x,7.83-x*x*.085,z) for x in [-1.52,-.8,0,.8,1.52]],.026)
line("keel",[(0,8.035,1.59),(0,8.09,1.18),(0,8.15,.65)],.059,"Paint",7)
for s in (-1,1):
    def sym(p):
        return [(s*x,z) for x,z in p]
    pocket("air curtain",sym([(1.95,1.44),(2.93,1.68),(2.92,.8),(2.28,.69)]),True,.27)
    for h in [.86,1.06,1.26]:
        l=2.24-(h-.85)*.38
        line("intake vane",[(s*x,surface.front(s*x,h)-.08,h+(x-l)*.1)
                            for x in [l,2.55,2.88]],.052,"Carbon",4)
    pocket("eye",sym([(1.09,1.926),(1.54,2.114),(2.79,2.169),(2.98,2.062),
                      (2.74,1.77),(1.76,1.81)]),True,.115)
    def led(path,name="split feather",r=.034,mat="Headlight"):
        line(name,[(s*x,surface.front(s*x,z)-.018,z) for x,z in path],r,mat,6)
    led([(1.23,1.94),(1.58,2.066),(2.02,2.08),(2.52,2.105),(2.81,2.11),(2.88,2.064)])
    led([(1.55,1.89),(1.84,1.86),(2.32,1.85),(2.69,1.83),(2.82,1.97)],r=.021)
    for x in [1.89,2.18,2.47]:
        y=surface.front(s*x,1.96)
        add(k.cylinder("projector bezel",(s*x,y-.066,1.961),.094,.084,"Alloy","Y",12))
        add(k.cylinder("projector",(s*x,y-.022,1.961),.063,.018,"Headlight","Y",12))
    line("splitter",[(s*x,y,z) for x,y,z in [(0,8.17,.54),(1.4,8.09,.54),(2.41,7.86,.54),
         (3.15,7.39,.55),(3.33,7.05,.58),(3.36,6.69,.79)]],.095,"Carbon",6)
    # Tension lines follow the finished curvature rather than planar decals.
    for pts in [[(2.25,2.34),(2.32,3),(2.27,4),(2.12,5.3),(1.87,6.55),(1.31,7.35)]]:
        samples=[(x+(u-x)*t/5,y+(v-y)*t/5)
                 for (x,y),(u,v) in zip(pts,pts[1:]) for t in range(5)]+[pts[-1]]
        line("hood shut",[(s*x,y,surface.top(x,y)+.003) for x,y in samples],.016)
    for j in range(4):
        y=4.21+j*.241
        line("hood gill",[(s*x,y-x*.19,surface.top(x,y-x*.19)) for x in [1.52,1.72,1.95]],.046,"Carbon",5)
    for pts in [[(2.17,2.92),(2.42,2.49),(2.54,1.96),(2.61,1.31),(2.55,.92),
                 (1.65,.83),(0,.83),(-1.64,.89),(-2.11,1.03),(-2.51,1.63),
                 (-2.64,2.31),(-2.51,2.96)]]:
        path=[]
        for (y,z),(a,h) in zip(pts,pts[1:]):
            for t in [0,.5,1]:
                if t==1 and (a,h)!=pts[-1]: continue
                u,f=y+t*(a-y),z+t*(h-z)
                path.append((s*(surface.side(u,f)-.002),u,f))
        line("door shut",path,.016)
    line("flush handle",[(s*(surface.side(u,2.37)+.021),u,2.37) for u in [-2.12,-1.81,-1.57]],.046,"AlloyDark",6)
    rail=[]
    for y,h in [(3.62,.91),(3.15,.74),(1,.66),(-1.15,.69),(-2.91,.86),(-3.56,1.2)]:
        x=s*surface.side(y,h)
        rail.append([(x-s*.27,y,.49),(x+s*.07,y,.455),(x+s*.154,y,.576),(x,y,h)])
    add(k.shade(k.loft("rocker",rail,"Carbon"),35))
    for t in range(3):
        u=2.85+.16*t
        line("brake relief",[(s*(surface.side(u,z)+.01),u,z) for z in [1.63,1.88,2.11]],.065,"Trim",4)
    pocket("rear scallop",sym([(.11,2.55),(.78,2.66),(2.89,2.73),(2.97,2.45),
                              (2.53,2.28),(1.68,2.34),(.6,2.38)]),False,.11)
    for path in [[(.24,2.53),(.82,2.61),(1.6,2.63),(2.35,2.66),(2.8,2.67),(2.9,2.5),(2.52,2.36)],
                 [(1.34,2.49),(2.32,2.48),(2.59,2.52)]]:
        line("red feather",[(s*x,surface.rear(x,z)+.024,z) for x,z in path],.042,"Taillight",6)
    line("rear marker",[(s*x,surface.rear(x,1.62)-.01,1.62) for x in [2.41,2.64,2.9]],.035,"Taillight")
pocket("venturi",[(-2.92,.55),(-2.85,1.36),(-1.6,1.49),(0,1.29),(1.6,1.49),(2.85,1.36),(2.92,.55)],False,.6)
for x in [-1.64,-1.14,-.6,0,.6,1.14,1.64]:
    add(k.prism("strake",[(-8.17,.39),(-8.08,1.06),(-7.1,1.24),(-6.68,.48)],"X",x-.039,x+.039,"Carbon"))
block("venturi shelf",(0,-7.7,.55),(5.67,.83,.17),"Carbon",.06)
for y,z,sign in [(surface.front(0,1.92),1.92,1),(surface.rear(0,2.05),2.05,-1)]:
    for s in [-1,1]:
        line("folded wing crest",[(0,y+sign*.032,z-.085),(s*.24,y+sign*.03,z+.088),
             (s*.078,y+sign*.03,z+.04)],.025,"Chrome")
parts.extend(b.finish(body,master,.88))
k.delete(master)

# The canopy is a hollow skin, not a solid bubble across the occupants.
rings=[]
for z,front,tail,width in [(2.71,3.78,-6.04,2.62),(3.08,3.23,-5.67,2.63),
        (3.39,2.56,-4.88,2.53),(3.92,1.52,-3.85,2.33),
        (4.33,.68,-2.84,2.08),(4.48,.24,-2.2,1.91),(4.56,-.28,-1.7,1.48)]:
    half=[(0,front),(.52*width,front-.07),(.9*width,front-.37),
          (width,front-.68),(width,(front+tail)*.5),(width*.96,tail+.84),
          (width*.84,tail+.5),(width*.48,tail+.11),(0,tail)]
    rings.append([(x,y,z) for x,y in half+[(-x,y) for x,y in half[-2:0:-1]]])
canopy=k.subdivide(k.loft("fastback",rings,"Paint"),1)
glass=b.inset(canopy,.028,"Window")
frame=k.copy(canopy,"pillars")
# Thin roof surround.
cut(frame,b.inset(canopy,.051,"Trim"))
side_window=[(2.16,3.13),(1.43,3.61),(.32,4.17),(-.63,4.284),(-1.63,4.22),
             (-2.33,4.026),(-3.33,3.55),(-3.41,3.39),(-1.92,3.24),(.9,3.11)]
cut(frame,k.prism("daylight",side_window,"X",-4,4,"Trim"))
cut(frame,k.prism("windshield",[(-2.25,2.93),(2.25,2.93),(1.83,4.14),(1.52,4.28),
          (0,4.34),(-1.52,4.28),(-1.83,4.14)],"Y",.18,4,"Trim"))
cut(frame,k.prism("backlight",[(-1.86,3.32),(1.86,3.32),(1.46,4.19),
          (0,4.28),(-1.46,4.19)],"Y",-6,-1.92,"Trim"))
cut(frame,k.box("open headliner",(-3,3),(-7,5),(-1,2.98),"Trim"))
parts.extend(b.finish(frame,canopy))
b.keep(glass,k.box("bounds",(-4,4),(-7,5),(2.93,4.35),"Window"))
# Drop the flat bottom of the glass volume above the cabin.
import bmesh
bm=bmesh.new()
bm.from_mesh(glass.data)
bmesh.ops.delete(bm,geom=[f for f in bm.faces if max(p.co.z for p in f.verts)<2.935],context="FACES")
bm.to_mesh(glass.data)
bm.free()
add(k.shade(glass,38))
roof=b.Surface(canopy)
for s in [-1,1]:
    line("B pillar",[(s*(roof.side(-1.51,z)-.022),-1.51,z) for z in [3.15,3.55,3.9,4.23]],.068)
    line("window welt",[(s*roof.side(y,z),y,z) for y,z in [(1.99,3.134),(.6,3.12),
         (-.8,3.19),(-1.95,3.24),(-3.22,3.37)]],.024,"Chrome")
    line("mirror arm",[(s*2.48,1.59,3.05),(s*2.99,1.48,3.22),(s*3.21,1.46,3.24)],.058)
    sections=[]
    for u,scale in [(2.95,.32),(3.12,.96),(3.57,1),(3.76,.46)]:
        sections.append([(s*u,1.39-(u-3)*.28+dy*scale,3.33+dz*scale) for dy,dz in
                       [(-.131,-.105),(.144,-.09),(.21,.02),(.055,.15),(-.122,.119)]])
    add(k.shade(k.loft("aero mirror",sections,"Paint"),50))
    line("repeater",[(s*3.18,1.532,3.34),(s*3.53,1.437,3.34),(s*3.69,1.36,3.34)],.021,"Indicator")
    add(k.shade(k.loft("mirror glass",[[(s*u,1.246-(u-3)*.28+dy,3.33+dz)
                 for dy,dz in [(0,-.076),(.03,-.076),(.03,.09),(0,.09)]] for u in [3.09,3.645]],"Chrome")))
k.delete(canopy)

# Saddle leather and charcoal, twin instrument pods and milled switch rail.
for s in [-1,1]:
    parts.extend([k.shade(o) for o in b.seat(s*1.04,-1.32,1.54,1.14)])
    for x in [.86,1.22]:
        line("webbing",[(s*x,-1.58,3.29),(s*x,-1.32,3.13),(s*x,-1.22,2.64),
             (s*x,-1.07,1.65)],.054,"Trim",4)
    block("door insert",(s*2.18,-.57,2.01),(.14,4.83,1.59),"Trim",.06)
    block("elbow rest",(s*2.07,-.42,2.07),(.2,2.54,.24),"Leather",.075)
    line("cabin light",[(s*2.087,-1.98,2.66),(s*2.08,.31,2.72),(s*2.07,1.58,2.8)],.013,"Headlight")
    block("door pull",(s*2.07,.41,2.42),(.09,.48,.056),"Alloy")
dash=[[(x,y,z) for y,z in [(.98,2.36),(1.07,2.88),(1.44,3.02),(2.36,3.08),
            (2.31,2.03),(1.18,2.05)]] for x in [-2.21,2.21]]
add(k.shade(k.loft("dash",dash,"Trim")))
block("transmission tunnel",(0,.02,1.48),(.67,3.56,.78),"Carbon",.065)
block("armrest",(0,-.99,1.894),(.55,1.16,.14),"Leather",.04)
block("selector gate",(0,.09,1.89),(.47,.72,.05),"AlloyDark")
block("display",(0,.947,2.59),(.93,.1,.477),"Glass",.033)
for j in range(7):
    block("switch",((j-3)*.103,.963,2.23),(.068,.067,.036),"Alloy")
parts.extend(b.steering_wheel(-1.038,.54,2.65,.365))
for x in [-1.31,-1.04,-.84]:
    block("pedal",(x,1.62,1.313),(.12,.1,.274),"Alloy")
for x in [-1.161,-.919]:
    add(k.cylinder("gauge surround",(x,.94,2.714),.119,.136,"Alloy","Y",16))
    add(k.cylinder("dial",(x,.86,2.714),.107,.04,"Trim","Y",16))
for x in [-.68,.68,1.45,1.68]:
    block("dash vent",(x,1.014,2.69),(.18,.129,.13),"AlloyDark")
block("rear shelf",(0,-2.919,2.897),(4.36,1.04,.3),"Trim")
block("rear liner",(0,-2.66,2.08),(4.41,.095,1.73),"Trim")
block("undertray",(0,-.1,.48),(4.81,12.7,.069),"Carbon")

# Stock exhaust and ducktail are discrete objects for the part assembler.
def exhaust(quad):
    result=[]
    for s in [-1,1]:
        for x in ([2.058,2.522] if quad else [2.26]):
            radius=.214 if quad else .31
            result.append(k.shade(b.exhaust_tip(s*x,-8.16,.981,radius,
                                  "AlloyDark" if quad else "Chrome",1 if quad else .72,.96),40))
            squash=1 if quad else .72
            bore=k.cylinder("bore",(0,0,0),radius-.048,.03,"Trim","Y",20)
            result.append(k.transform(bore,Matrix.Translation((s*x,-7.99,.981))
                                      @ Matrix.Diagonal((1/squash,1,squash,1))))
    return result

def wing(track):
    result=[]
    if track:
        for s in [-1,1]:
            result.append(k.prism("pylon",[(-7.12,2.95),(-7.37,3.05),(-7.93,3.82),(-7.66,3.82)],
                             "X",s*1.49-.066,s*1.49+.066,"AlloyDark"))
            result.append(k.prism("endplate",[(-7.26,3.97),(-8.16,4.07),(-8.17,3.7),(-7.35,3.64)],
                             "X",s*3.046-.04,s*3.046+.04,"Carbon"))
    loops=[]
    for x in [-3.05,-2.68,-1.66,0,1.66,2.68,3.05]:
        t=(abs(x)/3.05)**2
        if track:
            profile=[(-7.35,3.81),(-7.52,3.89),(-8.14,3.99),(-8.1,3.89),(-7.66,3.79)]
        else:
            profile=[(-7.26,3.02),(-7.43,3.171),(-7.78,3.256),(-8.06,3.327),(-8.015,3.11)]
        loops.append([(x,y+.4*t*(not track),z-.096*t*(not track)) for y,z in profile])
    result.append(k.shade(k.loft("aerofoil",loops,"Carbon" if track else "Paint")))
    return result

def group_parts(objs,label):
    for i,o in enumerate(objs):
        o.name=f"{label}.{i:02}"
    return objs

stock=group_parts(exhaust(False),"Exhaust")+group_parts(wing(False),"Spoiler")
# Swept, split-six concave wheel with lathed rim and grooved sidewall.
def forged():
    spokes=[]
    for i in range(6):
        mid=(i+.5)*math.pi/3
        spokes.extend([(mid-.144,.029,.029,(.388,.739,.044,.039,1)),
                       (mid+.144,.029,.033,(.271,.748,.052,.066,2))])
    items=[w._tire("falcon",48),*w._rim("falcon",48,"Chrome","Rubber",.241),
           *w._brake("falcon","Alloy"),*w._hub("falcon",.113,5,"AlloyDark")]
    face=w._spoked_face("falcon","AlloyDark",spokes,w._dish(.113,.253,1.43),.076,
                        .012,.012,stations=(.47,))
    for p in face.data.vertices:
        a=.205*math.hypot(p.co.y,p.co.z)**2
        p.co=Matrix.Rotation(a,3,"X")@p.co
    items.append(face)
    return items
wheel_parts=forged()
fine=[]
for radius,phase in [(.427,0),(.536,.132)]:
    for i in range(18):
        a=i*math.pi/9+phase
        fine.append(k.cylinder("drilling",(-.043,radius*math.cos(a),radius*math.sin(a)),.021,.008,"Trim","X",6))
fine.append(k.cylinder("valve",(.349,-.12,-.749),.023,.098,"Trim","X",8))
wheel_objs=[]
for label,side,y in [("FR",1,AXLES[0]),("FL",-1,AXLES[0]),("RR",1,AXLES[1]),("RL",-1,AXLES[1])]:
    transform=Matrix.Translation((side*TRACK,y,R))@Matrix.Rotation(0 if side>0 else math.pi,4,"Z")@Matrix.Scale(R/1.1,4)
    assembly=k.join([k.transform(k.copy(o),transform) for o in wheel_parts],"Wheel."+label)
    wheel_objs.append(assembly)
    finish=k.join([k.transform(k.copy(o),transform) for o in fine],"Wheel.Detail."+label)
    center=transform.translation
    for obj in [assembly,finish]:
        obj.data.transform(Matrix.Translation(-center))
        obj.location=center
    finish.parent=assembly
    finish.location=(0,0,0)
k.delete(*wheel_parts,*fine)
print("BODY",sum(k.triangles(o) for o in parts+stock),"WHEEL",k.triangles(wheel_objs[0]),flush=True)
for obj in parts:
    if obj.name.lower().startswith(("wheel","brake","rim","tire")):
        obj.name="Cabin."+obj.name
window=k.material("Window")
window.node_tree.nodes.get("Principled BSDF").inputs["Transmission Weight"].default_value=.64
window.node_tree.nodes.get("Principled BSDF").inputs["IOR"].default_value=1.35
# The two nearest cars get the live instrument overlay from VehicleDetail.
block("selector",(0,.09,2.02),(.081,.081,.242),"Chrome")
block("grip",(0,.09,2.148),(.157,.18,.123),"Leather",.041)
for x in [-1.161,-.919]:
    line("needle",[(x,.837,2.714),(x-.065,.837,2.768)],.01,"Indicator",4)
for i in range(4):
    block("equalizer",(-.317+i*.148,.891,2.57),(.096,.016,.027+i*.043),"Headlight")
def carbon_uv(objects):
    for obj in objects:
        if not any(m.name=="Carbon" for m in obj.data.materials):
            continue
        mesh=obj.data
        uv=mesh.uv_layers.new(name="Twill")
        for poly in mesh.polygons:
            axis=max(range(3),key=lambda i:abs(poly.normal[i]))
            for i in poly.loop_indices:
                p=mesh.vertices[mesh.loops[i].vertex_index].co
                uv.data[i].uv=(p[(axis+1)%3],p[(axis+2)%3])

def twill():
    tree=k.material("Carbon").node_tree
    shader=tree.nodes.get("Principled BSDF")
    y,x=np.indices((256,256))/8
    # Alternating over-two, under-two bundles, with a fine filament highlight.
    t=np.where((x//1-y//1)%4<2,x,y)
    weave=np.sin(math.pi*(t%1))*.87+.13*np.sin(6*math.pi*t)
    dx,dy=[(np.roll(weave,1,i)-np.roll(weave,-1,i))*.26 for i in [1,0]]
    folder=OUT/"textures"
    folder.mkdir(exist_ok=True)
    for suffix,socket,pixels in [
        ("ColorMap","Base Color",np.dstack([.008+.021*weave,.01+.023*weave,.014+.026*weave])),
        ("NormalMap","Normal",np.dstack([.5+dx,.5+dy,.5+.5*np.sqrt(1-4*(dx**2+dy**2))])),
        ("RoughnessMap","Roughness",.41-.17*weave),
        ("MetalnessMap","Metallic",.27+.13*weave)]:
        im=bpy.data.images.new("KestrelCarbon_"+suffix,256,256,alpha=False)
        if suffix!="ColorMap":
            im.colorspace_settings.name="Non-Color"
        if pixels.ndim==2:
            pixels=np.repeat(pixels[:,:,None],3,axis=2)
        im.pixels.foreach_set(np.dstack([pixels,np.ones_like(x)]).astype(np.float32).ravel())
        im.filepath_raw=str(folder/(im.name+".png"))
        im.file_format="PNG"
        im.save()
        im.pack()
        node=tree.nodes.new("ShaderNodeTexImage")
        node.image=im
        output=node.outputs[0]
        if socket=="Normal":
            normal=tree.nodes.new("ShaderNodeNormalMap")
            tree.links.new(output,normal.inputs["Color"])
            output=normal.outputs[0]
        tree.links.new(output,shader.inputs[socket])

carbon_uv(parts)
twill()
ys=[v.co.y for o in parts+stock for v in o.data.vertices]
print("Y",min(ys),max(ys),max(ys)-min(ys), "BODY FINAL",sum(k.triangles(o) for o in parts+stock),flush=True)
if "--release" in sys.argv:
    bpy.context.preferences.filepaths.save_version=0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/"KestrelR.blend"),compress=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"KestrelR.glb"),export_format="GLB",export_animations=False)
    bpy.ops.export_scene.fbx(filepath=str(OUT/"KestrelR.fbx"),object_types={"MESH"},bake_anim=False,path_mode="COPY",embed_textures=True)
    bpy.ops.wm.obj_export(filepath=str(OUT/"KestrelR.obj"),path_mode="RELATIVE")
    import re
    mtl=OUT/"KestrelR.mtl"
    mtl.write_text(re.sub(r"(?:\.\./)+KestrelCarbon_", "textures/KestrelCarbon_",mtl.read_text()))
    upgrades=group_parts(exhaust(True),"Quad")+group_parts(wing(True),"Track")
    carbon_uv(upgrades)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in upgrades:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT/"Upgrades.glb"),use_selection=True,export_format="GLB",export_animations=False)
    k.delete(*upgrades)
b.studio("#147C82",16)
scene=bpy.context.scene
scene.render.film_transparent=False
for name,angle in [("front34",36),("rear34",143)]:
    b.shot(VIEWS/(name+".png"),angle=angle,height=4.4,distance=33,size=(900,520))
if "--review" in sys.argv:
    for name,angle in [("front",0),("rear",180),("right",90),("left",-90)]:
        b.shot(VIEWS/(name+".png"),angle=angle,height=2.1,distance=34 if abs(angle)==90 else 23,size=(800,450))
    b.shot(VIEWS/"top.png",angle=90,height=35,distance=.6,size=(800,450))
    b.shot(VIEWS/"wheel.png",target=(3.1,5.13,1.255),lens=48,angle=69,height=.52,distance=5.7,size=(580,480))
    scene.view_settings.exposure+=1.6
    b.shot(VIEWS/"cabin.png",target=(-.5,.95,2.43),lens=20,angle=193,height=.69,distance=1.85,size=(800,450))
