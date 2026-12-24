/// A small creature with everything a sticker can do, to change into another.
String starter(String name) =>
    '''
# $name. See it move while you edit: wobbo preview
# A canvas is 300 x 300, x to the right and y down. Back to front.
@$name
part wave 214,186

# Feet, body and belly
f 4338a8 E 116,268 26 14 0
f 4338a8 E 184,268 26 14 0
f 6d5ef0 S 150,44 214,66 240,130 234,206 196,264 104,264 66,206 60,130 86,66
f a79dfa S 150,170 192,196 188,240 150,258 112,240 108,196

# Face. An eye is: x,y, half its width and height, tilt, pupil
eye 114,124 22,27 4 16
eye 186,124 22,27 -4 16
f ff9fb4 E 82,158 13 8 0
f ff9fb4 E 218,158 13 8 0

# A mouth for each mood; the other moods borrow these
?calm s 2a1f6b 5 C 136,156 150,163 164,156
?happy f 2a1f6b S 130,152! 150,157 170,152! 164,170 150,177 136,170
?sad s 2a1f6b 5 C 136,166 150,157 164,166

# Arms: the second belongs to the part called wave
s 6d5ef0 24 C 82,190 62,212 66,236
~wave s 6d5ef0 24 C 214,186 240,176 248,148

# It waves, and laughs when tapped
move hello 2.8 wave turn 0 22 -6 22 0 0 0
on tap laugh
state laugh then calm 1.6
''';
