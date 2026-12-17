# First Try trick props: hookup note (Batches 1 and 2, approved Dec 13, 2026)

Put the files at res://assets/models/props/. Godot 4 settings: Y-up, meters, import scale 1.0. They have no armature, animation or textures. Forward is -Z. Every material is flat (roughness 1, metallic 0), so the toon shader and outline work on them as they are.

## coffee_sip_prop.glb -> res://assets/models/props/coffee_sip_prop.glb
- 1,032 tris. Size 0.092 x 0.092 x 0.140 m.
- Nodes: CoffeeSipProp (root) > Cup, Lid. All origins are at (0, 0, 0).
- Pivot: the middle of the sleeve, which is the left-hand grip point.
- Forward: the lid faces -Z and the base points +Z. The cup lies along Z, so tilt it upright in the hand for the sip.
- Material slots: M_Cup_Paper, M_Cup_Sleeve, M_Cup_SleeveMark, M_Cup_Lid, M_Cup_LidWell.
- Collision: none needed while it's held. If it gets dropped or thrown, use a cylinder with radius 0.045 and height 0.14 along Z.

## defib_paddles_prop.glb -> res://assets/models/props/defib_paddles_prop.glb
- 1,448 tris (724 per paddle). Overall size 0.420 x 0.080 x 0.194 m. Each pad is 0.12 x 0.08 m and each handle is 0.12 m long.
- Nodes: DefibPaddlesProp (root, at the midpoint between the grips) >
  - PaddleL at (-0.15, 0, 0), its own grip pivot
  - PaddleR at (0.15, 0, 0), its own grip pivot
  - SparkPoint (empty) at (0, 0, -0.0805), where the pads meet when they rub together
- Forward: the pad faces point -Z. The handles and coiled cable stubs trail toward +Z.
- Material slots: M_Defib_Handle, M_Defib_Pad, M_Defib_Face, M_Defib_Button, M_Defib_Cable.
- Collision: none needed while held. If one is ever needed, use a box of 0.12 x 0.08 x 0.03 m on each pad.

# Batch 2 (same rules: res://assets/models/props/, Y-up, meters, scale 1.0, forward -Z, screens +Z)

## fushigi_ball_prop.glb
- 1,064 tris, 0.10 m ball. Root FushigiBallProp is the mesh (no children). Pivot at the center.
- Materials: M_Fushigi_Base, M_Fushigi_Shine, M_Fushigi_Shade. The shine is painted on the +Z side, with no transparency.
- Collision: sphere, radius 0.05.

## yoyo_prop.glb
- 592 tris, 0.040 wide x 0.056 m across. YoyoProp > YoyoBody, StringAttach (empty). All of them sit at the axle (0,0,0).
- The axle runs along X, so spin YoyoBody around local X. The string attaches at StringAttach.
- Materials: M_Yoyo_Body, M_Yoyo_Accent, M_Yoyo_Axle.
- Collision: cylinder, radius 0.028, height 0.04, axis X.

## cereal_bowl_prop.glb
- 1,212 tris. The bowl is 0.15 x 0.06 m, and the whole prop with the spoon is 0.199 m wide.
- CerealBowlProp (pivot under the bowl base, where the left palm holds it) > Bowl (0,0,0) and Spoon (origin at its handle end, (0.1237, 0.0663, 0)). The spoon rests across the right rim with its head in the milk.
- Materials: M_Bowl, M_Milk, M_Cereal_Oat, M_Cereal_Choc, M_Spoon.
- Collision: cylinder on Bowl, radius 0.075, height 0.06.

## selfie_phone_prop.glb
- 368 tris, 0.072 x 0.15 x 0.008 m plus a camera bump. The root SelfiePhoneProp is the body mesh. Its pivot is centered left to right, 0.0375 m up from the bottom edge.
- Child Screen at (0, 0.0375, 0.0041) faces +Z, toward the player. It has its own material, M_Screen, and a UV that fills 0-1 (upright from +Z), ready for a live picture. The back camera faces -Z.
- Materials: M_Phone_Body, M_Phone_Bezel, M_Phone_Bump, M_Phone_Lens, M_Screen.
- Collision: box 0.072 x 0.15 x 0.008, centered at (0, 0.0375, 0).

## autograph_marker_prop.glb
- 560 tris, 0.135 m long and 0.015 m across with the cap on. AutographMarkerProp (pivot at the grip) > Body (0,0,0), Cap (origin (0,0,0.002)), MarkerTip (empty, (0,0,-0.0405)).
- The cap is on in the file. Move Cap about 0.07 m toward -Z to clear the tip. The tip points -Z.
- Materials: M_Marker_Body, M_Marker_Label, M_Marker_Cap, M_Marker_Tip.
- Collision: none needed.

## handheld_console_prop.glb
- 712 tris, 0.17 x 0.08 x 0.022 m. The root HandheldConsoleProp is the body mesh, with its pivot at the center. It's held in both hands.
- Child Screen at (0, 0.005, 0.0111) faces +Z. It has its own material, M_Screen, and a UV that fills 0-1, ready for the clip.
- Materials: M_Console_Body, M_Console_Bezel, M_Console_Dpad, M_Console_ButtonA, M_Console_ButtonB, M_Screen.
- Collision: box 0.17 x 0.08 x 0.022.

## blunt_prop.glb
- 336 tris, 0.11 m long and 0.012 m across. The root BluntProp is the wrap mesh, with its pivot 0.03 m from the unlit end.
- Child Ember at the lit tip (0, 0, -0.0779), pointing -Z. Its own material, M_Ember (orange-red), has no emission yet, so add the glow in code.
- Materials: M_Blunt_Wrap, M_Blunt_Twist, M_Blunt_Ash, M_Ember.
- Collision: none needed.
