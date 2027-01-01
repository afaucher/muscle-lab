# Scene 1, Hospital: inventory

What each room is made of, and the themes that come out of it. The ward and the barricade are built in the game; the others get a section when they are.
Code: `godot/world/hospital.gd` (what all rooms share), `ward.gd` and `barricade.gd` (rooms), `ward_props.gd` (furniture), `curtain.gd`, `scripts/ward_stage.gd` and `barricade_stage.gd` (who comes when).

## Themes so far (proposed)

1. **Cloth hides, and does not protect.** Curtains, sheets. You read shadows on it and shoot through it; so do they.
2. **Green below, cream above.** Tiles to shoulder height, a black strip, then cream. The dirtier the wall, the deeper in the building.
3. **Warm light means somebody.** Ceiling lights are cold and green; only bedside lamps and the lift are warm. Night through the windows is blue.
4. **The building still gives orders.** Painted signs (NURSES, NOW WASH YOUR HANDS, ADMINISTRATION) lead you on.
5. **Things on wheels.** Beds, cart, drips, wheelchairs: some pushed aside, some on their side.

## Cover

| Kind | How it behaves | Ward | Barricade | Ideas for other rooms |
|---|---|---|---|---|
| Soft | stops some rounds, then none | linen cart (9 pistol rounds, then it is shot through) | the mattress beside the gap (theirs: 8 rounds, then it falls over) | a folding screen |
| Low, solid | get down behind it, see over it | nurses' desk, one counter each way | trolley loaded with steel cases | steel kitchen counters, reception counter, overturned trolley |
| Tall, narrow | stand behind it, step out to shoot | the two tiled columns at the desk | none | lift door frame, oxygen cage, door post |
| Hides only | nobody sees you, nothing stops | drawn curtains (theirs, not yours yet) | none | frosted glass, steam, hanging sheets |

## Route (in the ride; the ward and the barricade are built in the game)

Ward, lift lobby, lift to the ground floor, **barricade**, **kitchens**, kitchen stairs down, morgue, boiler room, service lift up, entrance hall, gallery, reception, his office.

| Room | Role | What it has of its own |
|---|---|---|
| Barricade | why you cannot walk straight to Administration | beds, cabinets and mattresses to the ceiling, built from the other side; one gap about 1.5 m wide, a gunman behind it |
| Kitchens, 15 x 14 m | the staff way round | two long steel counters, hanging pans, a stove, a serving hatch with a gunman, a cold store with hanging meat |
| Morgue | shares its cooling with the kitchen cold store | steel lockers that open, covered tables |

To do in the game: pans that swing and clang when something brushes past.

## Ward 3

**Role:** where patients were kept. First look at how many there were. **Size:** 11 x 36 m, 3.4 m high.

| | |
|---|---|
| Light | four working ceiling panels, moonlight in strips through the planked windows, a warm lamp behind each occupied curtain, the lift. Nothing lights up without a lamp to come from |
| Walls | small tiles, each a little askew so a lamp breaks up over them, green to 1.35 m and cream above, cracked, fallen off in patches, rust streaks, damp at the floor |
| Floor | vinyl squares in two greens, polished enough to mirror the ceiling panels, worn down the middle, lifted in places, wet patches, old blood, wheel marks |
| Ceiling | square panels with water rings, five missing with wires hanging; six light panels, four of them working |
| Left wall (outside) | five tall steel windows, boarded up, night behind; a radiator under each |
| Right wall (inside) | no windows; the door you come in by |
| Far end | double doors with small windows, the lift lobby behind, sign: ADMINISTRATION |
| Along both walls | service trunk with sockets and oxygen over the beds, pipes under the ceiling, painted bed numbers 1 to 22 |
| Beds | 22, heads to the wall, steel hoops with flaked cream paint, castors, charts, sheets half off. 0.62 m of room beneath |
| Curtains | nine bays drawn, two of them with only a coat on a drip stand; the rest pushed back. Pleated cotton, net along the top, blood thrown across some |
| Desk | a third of the way down, in the middle of the aisle between two columns, a counter each way; files, monitor, telephone, papers |
| Props | bedside cupboards, drip stands, linen cart, two wheelchairs, sink and mirror, oxygen bottles, chairs, a body under a sheet, papers, broken tiles |
| To take | shotgun and medkit on the near counter |
| To shoot | bottles and jars, one gas bottle far down the ward |

**Distances:** cart to feeding pair 10 m, to the far doors 33 m. Desk to the nearest bay 4 m, to the crawler 5 m, to the far doors 20 m.

**Not there yet:** sound of its own (curtain rings, the crawler on vinyl), a feeding pose for the two at the body, the cart looking shot to pieces.

## Barricade (ground floor corridor)

**Role:** why you cannot walk straight to Administration. Somebody is keeping you out. **Size:** 4.4 x 19 m, 3 m high.

| | |
|---|---|
| Light | two working ceiling panels and one that flickers over the far doors; a work lamp in the entrance hall behind the barricade that comes through every crack and throws the gunman's shadow on your wall; a warm lamp in the porters' room; the lift |
| Walls | the ward's tiles; a wooden hand rail and a steel bump strip along both sides, a board of notices, a fire hose in a red box |
| Ceiling | panels, four missing; pipes on both sides |
| One end | the barricade: cupboard, mattress, bed on its end, chest of drawers, filing cabinets, wardrobe, suitcases, chair, wheelchair, a bed on its side, a door, rolled mattresses, tied with strips of sheet. You see backs and undersides: it was built from the other side |
| The gap | 1.5 x 0.9 m at eye height; behind it the entrance hall: lamp on a stand, the foot of the great stair |
| Other end | double doors to OUTPATIENTS |
| Right | the lift, PORTERS |
| Left | KITCHENS, staff only: the way round |
| Signs | GROUND FLOOR, ADMINISTRATION right, OUTPATIENTS left, opposite the lift; ADMINISTRATION straight on, right in front of the barricade |
| To take | medkit on the bed behind you |

**Who:** one at the gap with a pistol, in front of the lamp; one in the corridor with its back to you; then two from the porters' room, three from Outpatients behind you, and a second gunman for the gap. Eight in all.
**Distances:** trolley to the gap 10 m, to the gunman 14 m, to the porters' door 6 m, to the doors behind you 8 m.

**Not there yet:** sounds of its own (lift bell, furniture creaking), the mattress showing its bullet holes.
