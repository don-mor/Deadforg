"""Build the 21 playable receiver records from the existing art catalogue. Preserve item IDs."""
import json,re
# Order is the same in all three families. Never infer the ammunition from a barrel ID.
FAMILIES = {
    # art, display names, recoil, horizontal drift, reload recovery, handling, cone
    'AK': ('АК','AK', 1.00,1.00,1.00,1.00,1.00),
    'M4': ('М4','M4', .80,.80,.85,.93,.87),
    'DP': ('Дизельпанк','Dieselpunk',1.28,1.19,1.19,1.18,1.12),
}
MODELS = {
    'AK': ['rifle','pump','crossbow','ak_stun','ak_plasma','ak_acid','ak_laser'],
    'M4': ['pistol','m4_shot','marksman','smg','m4_plasma','m4_acid','emitter'],
    'DP': ['revolver','dp_shot','dp_dart','dp_stun','cannon','lmg','dp_laser'],
}
# A damage number is per round before pellets, rarity, sharpening, base/barrel share and upgrades.
# shot interval, mode and damage are specific to the frame, the other properties to the projectile.
# recoil, lateral ratio, range, spread, one-round loading, extra projectile properties, (damage, cooldown, mode)[3]
TYPES = {
    'SLUG': ('single','Пуля','Bullet', 3.80,.36,65.,.51,1.19,{},[(30.,.165,'burst'),(32.,.265,'semi'),(48.,.36,'semi')]),
    'SHOT': ('scatter','Дробь','Buckshot', 7.60,.29,23.,6.6,1.47,{'pellets':8},[(91.,.69,'semi'),(76.,.57,'semi'),(112.,.84,'semi')]),
    'DART': ('bolt','Стрела','Arrow', 2.55,.18,88.,.17,1.36,{'speed':56.,'gravity':7.8,'pierce':1},[(84.,.84,'semi'),(72.,.70,'semi'),(109.,1.04,'semi')]),
    'STUN': ('stun','Электрошок','Arc', 2.96,.64,26.,.88,1.29,{'chain':2,'stun':.32},[(24.,.305,'auto'),(19.,.235,'auto'),(33.,.40,'auto')]),
    'PLASMA': ('plasma','Плазма','Plasma', 6.10,.28,52.,.69,1.71,{'speed':25.,'radius':2.35},[(75.,.81,'semi'),(64.,.69,'semi'),(97.,1.07,'semi')]),
    'ACID': ('acid','Кислота','Acid', 4.35,.49,39.,1.25,1.43,{'speed':19.,'gravity':7.0,'radius':1.32},[(31.,.42,'auto'),(26.,.355,'auto'),(43.,.56,'auto')]),
    'LASER': ('beam','Лазер','Laser', 1.24,.15,50.,.10,1.20,{},[(16.,.090,'auto'),(14.,.078,'auto'),(21.,.127,'auto')]),
}
# Staggered patterns control the camera as well as the first-person model. Unrelated to spread RNG.
SPRAY={
    'SLUG':[(.13,1),(.48,1.94),(-.19,2.77),(-1.18,3.55),(-.78,4.14),(.48,4.68),(1.6,4.42),(1.,4.18),(-.1,4.32),(-.84,4.2)],
    'SHOT':[(-.31,1),(.52,1.85),(.91,2.8),(.18,3.06),(-.67,3.4),(-.49,3.15)],
    'DART':[(.06,1),(-.14,1.52),(-.23,1.97),(.1,2.34),(.21,2.52),(.11,2.25)],
    'STUN':[(.53,1),(-.61,1.39),(.77,1.93),(-.88,2.18),(.64,2.62),(-.56,2.47)],
    'PLASMA':[(-.19,1),(-.45,1.68),(-.64,2.23),(-.25,2.61),(.27,2.9),(.25,2.73)],
    'ACID':[(.47,1),(.21,1.5),(-.67,1.98),(-1.18,2.12),(-.78,2.63),(.69,2.49),(1.07,2.20)],
    'LASER':[(.03,1),(.15,1.39),(.38,1.8),(.74,2.13),(.65,2.41),(.31,2.65),(-.26,2.45),(-.39,2.26),(-.21,2.16)],
}
# Multipliers for the barrel's share of damage, time, reach, cone, vertical and horizontal impulse, settling.
BARRELS={
    'straight_barrel': ('Нарезной ствол','Rifled',1.,1.,1.,1.,1.,1.,1.),
    'scatter_barrel': ('Короткий ствол','Short',.94,.84,.77,1.30,1.29,1.28,1.16),
    'piercer': ('Прецизионный ствол','Precision',1.24,1.19,1.33,.68,.83,.68,.98),
    'bolt_rail': ('Ствол с направляющей','Guided',1.09,1.07,1.16,.85,.92,.72,.91),
    'laser_lens': ('Облегчённый ствол','Lightweight',.88,.86,.92,1.06,1.14,1.15,.84),
    'plasma_coil': ('Ребристый ствол','Finned',1.02,.96,.96,1.08,.88,.95,1.04),
    'rocket_tube': ('Тяжёлый ствол','Heavy',1.36,1.25,1.08,.94,.68,.75,1.10),
}
def q(a):return json.dumps(a,ensure_ascii=False)
def lines(d):return ',\n'.join(q(k)+': '+q(v) for k,v in d.items())
def make(src,art):
    s=src.decode('utf8')
    def rewrite(name,new):
        nonlocal s
        start=s.index('"'+name+'": {',s.index('models = {'))
        end=s.index('\n}',start)
        s=s[:start]+q(name)+': {\n'+new+s[end:]
    def sub(a,b):
        nonlocal s
        assert s.count(a)==1,a
        s=s.replace(a,b)
    sub('["Основа", "Frame"]','["Ствольная коробка", "Receiver"]')
    sub('["Рукоять", "Grip"]','["Пистолетная рукоятка", "Pistol grip"]')
    sub('"box_mag", "haft", "blade")','"box_mag", "grip_pad", "haft", "blade")')
    # One neutral compatibility tag keeps the existing resource validator usable for universal barrels.
    labels={v[0]:list(v[1:3]) for v in TYPES.values()}
    labels['universal']=['Универсальный','Universal']
    s=s[:s.index('profiles = {')]+ 'profiles = {\n'+lines(labels)+',\n'+s[s.index('"stab": ['):]
    additional=[]
    for n,(family,(ru,en,k,x,settle,hand,cone)) in enumerate(FAMILIES.items()):
        for slot,(cartridge,(profile,title,label,impulse,side,reach,spread,reload,extras,agility)) in enumerate(TYPES.items()):
            mid=MODELS[family][slot]
            dmg,interval,mode=agility[n]
            scene=family+'-REC-'+cartridge
            assert ('"'+scene+'": {') in art
            data={'slot':'base','name_ru':ru+' · '+title,'name_en':en+' · '+label,'receiver':scene,'family':family,
                  'profile':profile,'mode':mode,'damage':dmg,'cooldown':interval,'range':reach,'spread':round(spread*cone,4),
                  'recoil':round(impulse*k,5),'lateral':round(side*x,5),'settle':settle,'weight':hand,
                  'capacity':1,'reload':round(reload*hand,4),'pellets':1,**extras}
            curve=[]
            for j,(yaw,height) in enumerate(SPRAY[cartridge]):
                curve.extend([round(yaw*(1.,-.84,1.12)[n],4),round(1+(height-1)*(1.,.96,1.03)[n],4)])
            block=lines(data)+',\n"spray_loop": 2, "spray": PackedVector2Array('+', '.join(map(str,curve))+')'
            if '"'+mid+'": {' in s:rewrite(mid,block)
            else:additional.append(q(mid)+': {\n'+block+'\n}')
    assert len(additional)==11
    sub('models = {','models = {\n'+',\n'.join(additional)+',')
    for key,(title,label,d,t,r,spread,kick,side,settle) in BARRELS.items():
        rewrite(key,lines({'slot':'barrel','name_ru':title,'name_en':label,'profile':'universal','damage':d,
                           'cooldown':t,'range':r,'spread':spread,'recoil':kick,'lateral':side,'settle':settle,'pellets':1}))
    assert s.count('"slot": "base"')==21 and s.count('"slot": "barrel"')==7
    return s.encode('utf8')
