"""Measured R2 envelopes: main building A1–7 and western blocks B1–8.

Stationing is in plan pixels; local facade coordinates are in metres, +Y
inwards. A window replaces part of a wall, never a decal on a closed proxy.
"""
import math
from campus_street_details import _Batch
from campus_commons import ROOMS


class Skin(_Batch):
    def rect(self, left, right, low, high, depth=0):
        if right <= left or high <= low:
            raise ValueError(f'Inverted facade cell: {left,right,low,high}')
        return [self.vertex(x, depth, z) for x, z in
                ((left, low), (right, low), (right, high), (left, high))]

    def panel(self, material, *rect):
        self.face(material, *self.rect(*rect))

    def opening(self, wall, trim, glass, cell, cut, recess, tile):
        """A continuous ring, recessed returns, chamfered frame and one pane."""
        a, b, lo, hi = cut
        mouth = self.rect(*cut)
        back = self.rect(*cut, recess-.055)
        sash = self.rect(a+.062, b-.062, lo+.062, hi-.062, recess)
        self.bridge(wall, self.rect(*cell), mouth)
        self.bridge(wall, mouth, back)
        self.bridge(trim, back, sash)
        self.glaze(glass, sash, tile)

    def glaze(self, glass, sash, tile):
        if not hasattr(self, 'atlas'):
            self.atlas = {}
        self.atlas[len(self.faces)] = tile % 16
        self.face(glass, *sash)

    def link(self, name, collection):
        if not self.faces:
            return
        super().link(name, collection)
        if not hasattr(self, 'atlas'):
            return
        # Preserve per-window image coordinates for Android as well as PC.
        # apply_metric_box_uv will project all the other material slots.
        mesh = collection.objects[name].data
        uv = mesh.uv_layers.new(name='UVMap').data
        for index, cell in self.atlas.items():
            for loop, (u, v) in zip(mesh.polygons[index].loop_indices,
                                    ((.02,.98),(.98,.98),(.98,.02),(.02,.02))):
                uv[loop].uv = ((cell % 4 + u)/4, 1-(cell//4 + v)/4)


def _keep_roofs(obj, blocks, convert, scale):
    """Discard proxy walls and glued-on bays.
    Keep surveyed pitched roofs, copings, rooftop lattice, gold sphere and glyphs.
    """
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    matrix = obj.matrix_world
    regions = []
    for block in blocks:
        l, r, n, s = block['rect']
        x0, y0, _ = convert(l-1.6, 0, s+1.6)
        x1, y1, _ = convert(r+1.6, 0, n-1.6)
        regions.append((x0, x1, y0, y1, block['height']*scale-.003))
    remove = []
    for face in bm.faces:
        x, y, _ = matrix @ face.calc_center_median()
        z = min((matrix @ v.co).z for v in face.verts)
        if not any(x0 <= x <= x1 and y0 <= y <= y1 and z >= roof
                   for x0, x1, y0, y1, roof in regions):
            remove.append(face)
    if not remove or len(remove) == len(bm.faces):
        raise ValueError(f'R2 roof split failed: {obj.name}')
    bmesh.ops.delete(bm, geom=remove, context='FACES')
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def _row(core, mid, mats, width, height, floors, bays, seed, principal, doors, px):
    wall, stone, metal, glass = mats
    pitch, storey = width/bays, height/floors
    half = min(pitch * (.399 if principal else .36), 1.58)
    for floor in range(floors):
        base = floor * storey
        mid_z = base + storey*.54
        lo, hi = mid_z-.84, mid_z+.84
        for bay in range(bays):
            x = (bay+.5)*pitch
            a, b = x-half, x+half
            cell = (bay*pitch, (bay+1)*pitch, base, base+storey)
            if not floor and any(abs(x-u)<pitch/2+4*px+.12 for u in doors):
                # Replace the complete affected bays with one lintel, not a glass plane.
                continue
            core.opening(wall, metal, glass, cell, (a,b,lo,hi), .245 if principal else .19,
                         seed + floor*7 + bay*5 + floor*bay)
            # The sill extends back beneath the sash, not into the clear opening.
            mid.box(stone, x, .026, lo-.021, 2*half+.17, .38, .095)
            mid.box(metal, x, .16 if principal else .115, mid_z, .064, .104, hi-lo-.095)
            if principal:
                mid.box(metal, x, .171, hi-.49, 2*half-.10, .082, .053)
                mid.box(stone, x, -.058, hi+.065, 2*half+.18, .16, .115)
        if floor and principal:
            core.box(stone, width/2, -.04, base+.04, width, .13, .115)
    last = 0.
    for u in sorted(doors):
        a, b = u-4*px, u+4*px
        left = max(0,math.floor((a-.12)/pitch)*pitch)
        right = min(width,math.ceil((b+.12)/pitch)*pitch)
        core.panel(wall,left,a,0,storey)
        core.panel(wall,b,right,0,storey)
        core.panel(wall,a,b,2.56,storey)
        for sign in (-1,1):
            core.box(stone,u+sign*(4*px+.13),-.066,1.32,.245,.32,2.64,.022)
            for i in range(3):
                mid.box(metal,u+sign*(4*px+.35+i*.117),-.072,1.34,.047,.179,2.67)
        core.box(metal,u,-.53,2.74,2*4*px+1.38,1.22,.12,.045)
        mid.box(stone,u,-1.13,2.795,2*4*px+1.43,.075,.15)
        core.box(stone,(a+last)/2,-.018,.265,a-last,.106,.51)
        last = b
    core.box(stone,(width+last)/2,-.018,.265,width-last,.106,.51)
    core.box(stone, width/2, -.042, height-.16, width, .19, .16)


def _elevations(key, blocks, convert, collection, mats, scale, px):
    """Walk the exposed perimeter only; suppress common walls at courtyard joins."""
    data = blocks[key]
    l, r, n, s = data['rect']
    height = data['height']*scale
    main = key.startswith('A')
    floors = (6 if key in ('A1','A2','A3') else 5) if main else {'B1':2,'B2':3}.get(key,6)
    core, mid = Skin(convert), Skin(convert)
    wall, stone, metal, glass = mats
    # left-to-right as seen from each outside face
    for idx, (x,z,angle,span) in enumerate(((l,s,0,r-l),(r,s,90,s-n),
                                          (r,n,180,r-l),(l,n,-90,s-n))):
        if key == 'A3' and idx == 0:
            continue  # custom curtain wall and real traversable main entrance
        dx, dz = round(math.cos(math.radians(angle))), -round(math.sin(math.radians(angle)))
        cuts = {0,span}
        neighbours = []
        if main:
            for other, spec in blocks.items():
                if other == key or spec['group'] != 'A':
                    continue
                a,b,c,d = spec['rect']
                if not (a <= x+dz*.1 <= b if dz else c <= z+dx*.1 <= d):
                    continue
                t0,t1 = sorted(((a-x)*dx,(b-x)*dx) if dx else ((c-z)*dz,(d-z)*dz))
                t0,t1 = max(0,t0), min(span,t1)
                if t1 > t0:
                    neighbours.append((t0,t1,spec['height']*scale))
                    cuts.update((t0,t1))
        for start, end in zip(sorted(cuts), sorted(cuts)[1:]):
            for part in (core, mid):
                part.at(x+dx*start,z+dz*start,0,angle)
            length = (end-start)*px
            bottom = max((h for i,j,h in neighbours if i<=start and end<=j),default=0)
            if bottom >= height-.01:
                continue
            if bottom or length < 2.8:
                core.panel(wall,0,length,bottom,height)
                continue
            if key in ('A1','A2') and idx == 0:
                bays = 8
            elif not main and dx:
                bays = 14 if floors < 6 else 19
            elif not main:
                bays = 3
            else:
                bays = max(1, round(length/3.98))
            doors = []
            for row in ROOMS:
                if row[0] != key or (row[3] != angle and not (len(row)>9 and angle==0)):
                    continue
                u = ((row[1]-x)*dx + (row[2]-z)*dz - start)*px
                if 0 < u < length:
                    doors.append(u)
            _row(core,mid,mats,length,height,floors,bays,idx*3+int(key[1:]),main,doors,px)
            if not main and dx:
                # Stair-core accents break the rhythm on the long west-perimeter elevations.
                for col in (bays//3, bays-bays//3):
                    xc = col*length/bays
                    core.box(stone,xc,-.074,height/2,.39,.21,height,.04)
                    mid.tube(metal,[(xc,-.216,.36),(xc,-.216,height-.24),(xc,-.08,height-.10)],.055)
                if data['description']=='坡顶':
                    core.box(metal,length/2,-.15,height-.028,length+.48,.35,.15)
            if main and idx == 0 and key in ('A1','A2'):
                for j in range(bays+1):
                    xc = max(.21,min(length-.21,j*length/bays))
                    core.box(stone,xc,-.086,height/2,.34,.228,height,.035)
                    mid.box(metal,xc,-.208,height/2,.068,.025,height-.46)
                # Signboard straddles one spandrel. Keep the lettering in front of the frame.
                core.box(stone,length/2,-.182,height*.5,22.0,.095,1.86,.035)
    core.link('Arch_'+key+'_Shell',collection)
    mid.link('ArchMid_'+key+'_Sashes',collection)


def _entrance(collection, convert, scale, px, mats):
    wall, stone, metal, glass = mats
    front, ribs, close = (Skin(convert) for _ in range(3))
    for part in (front,ribs,close):
        part.at(781.5,663,0)
    half = 45.5*px
    edge = 33.5*px
    bottom, top = 4.7*scale, 24.1*scale
    # Continuous rain screen with structural pressure caps and opaque floor spandrels.
    for i in range(14):
        a,b = (-edge+2*edge*j/14 for j in (i,i+1))
        for level in range(5):
            lo = bottom + level*(top-bottom)/5
            hi = bottom + (level+1)*(top-bottom)/5
            front.glaze(glass,front.rect(a,b,lo,hi-.34,.08),i+level*7)
            front.panel(metal,a,b,hi-.34,hi,.064)
        ribs.box(stone,a,-.02,(bottom+top)/2,.108,.244,top-bottom)
    ribs.box(stone,edge,-.02,(bottom+top)/2,.108,.244,top-bottom)
    for i in range(5):
        lo = bottom+i*(top-bottom)/5
        for z in (lo+.98,lo+(top-bottom)/5-.34):
            ribs.box(metal,0,-.008,z,edge*2,.19,.085)
    front.panel(wall,-edge,edge,top,25*scale)
    # Two flanking glazed stair towers, returned reveals and projecting stone fins.
    for side in (-1,1):
        a,b = sorted((side*edge,side*half))
        x = (a+b)/2
        front.panel(wall,a,b,0,1.18)
        for i in range(6):
            lo,hi = 1.18+i*3.95,1.18+(i+1)*3.95
            front.opening(wall,metal,glass,(a,b,lo,hi),(x-.93,x+.93,lo+.18,hi-.19),.26,i+8)
        front.panel(wall,a,b,1.18+6*3.95,25*scale)
        ribs.box(stone,side*(edge+.39),-.13,12.5*scale,.69,.38,25*scale,.065)
    # Entry tunnel: front at 663, door at 655.7. Do not cover the moving door.
    bottom_door, head = 1.16,4.25
    depth = (663-656.1)*px
    opening = (799-781.5)*px
    for side in (-1,1):
        a,b = sorted((side*opening,side*edge))
        front.opening(metal,stone,glass,(a,b,0,bottom),(a+.18,b-.18,1.22,4.22),.16,4+side)
        for j in range(1,4):
            ribs.box(metal,a+(b-a)*j/4,.10,2.72,.068,.10,2.96)
        ribs.box(stone,side*(opening+.045),depth/2,2.705,.09,depth,head-bottom_door)
        ribs.box(metal,side*(4.5*px+.055),depth-.036,2.4,.099,.15,2.51)
    front.panel(metal,-opening,opening,head,bottom)
    ribs.box(stone,0,depth/2,head+.045,opening*2,depth,.09)
    ribs.box(stone,0,depth/2,1.12,opening*2,depth,.08)
    ribs.box(metal,0,depth-.036,3.71,9*px+.21,.15,.11)
    # Recessed soffit, front fascia, diagonal corner returns and stone column shoes.
    ribs.box(metal,0,-.25,4.83,22.24,2.08,.30,.14)
    ribs.box(stone,0,-.29,4.984,22.49,2.21,.09,.12)
    for j in range(-9,10):
        close.box(stone,j*1.12,-.54,4.66,.045,1.48,.064)
    for x in (747,767,796,816):
        for z,w,h in ((1.29,.85,.26),(1.49,.765,.14),(4.57,.81,.19),(4.69,.94,.095)):
            ribs.box(stone,(x-781.5)*px,-2.2*px,z,w,w,h,.045)
    # The six treads match _analytic_ground. A clipped stone nosing catches side light.
    for j in range(6):
        width = (77+2*j)*px
        end = (676+(5-j)*1.5-663)*px
        h = .18*(j+1)*scale
        front.box(stone,0,(2*px-end)/2,h/2,width,end+2*px,h)
        close.box(metal,0,-end-.009,h-.042,width+.008,.031,.039,.009)
    front.link('Campus_V502_Facade',collection)
    ribs.link('Campus_3D_Frames_Railings',collection)
    close.link('ArchNear_A3_Soffit',collection)


def populate(collection, layout, convert, make_mat, atlas):
    import bpy
    blocks = layout['blocks']
    scale = layout['uniformScale']
    px = math.dist(convert(0,0,0),convert(100,0,0))/100
    stone = make_mat('Mat_Limestone',(.63,.575,.48),.74)
    trim = make_mat('Mat_Anodised',(.085,.112,.142),.33,.52)
    glass = make_mat('Mat_InsetGlass',(.085,.15,.23),.15,.34,double_sided=True)
    nodes = glass.node_tree.nodes
    tex = nodes.new('ShaderNodeTexImage')
    tex.image = atlas
    glass.node_tree.links.new(tex.outputs['Color'],nodes['Principled BSDF'].inputs['Base Color'])
    for group in ['A']+['B'+str(i) for i in range(1,9)]:
        keys = [key for key,b in blocks.items() if b['group']==group]
        _keep_roofs(bpy.context.scene.objects[group], [blocks[k] for k in keys],convert,scale)
        for key in keys:
            mat = 'front_brick' if group=='A' else ('terrace' if key in ('B1','B2') else 'brick')
            mats = (bpy.data.materials[mat],stone,trim,glass)
            _elevations(key,blocks,convert,collection,mats,scale,px)
    _entrance(collection,convert,scale,px,(bpy.data.materials['front_brick'],stone,trim,glass))
