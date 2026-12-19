# Making a lift's guide

Every guide shows the same two people, the man and the woman in `sheets/`,
in the same thin black line on white, with only the muscles the lift counts
toward coloured. They are made in Google Flow: pictures are free (there is
a limit on how many at a time), and a clip costs 9 credits.

1. **Draw the hardest position**, in image mode, 9:16 (16:9 for a lift done
   lying down), from the character sheet and the equipment sheet. Say which
   way he faces, where every joint is, which muscles are red-orange and that
   everything else is plain white.
2. **Look at it at full size.** It must be right before it is paid for: no
   line across the waist or hip (it comes out as shorts), both bare feet in
   view (a hidden foot grows a shoe once it moves), no muscle coloured that
   the lift doesn't count, the weight on the floor when it should be.
3. **Draw the other end** from that picture: "the top position of this same
   lift, his bare feet at exactly the same place". The feet should land on
   the same pixels. Only a lift where the body stays still and the arms
   move, such as a curl, can do without.
4. **Draw her** from each of his pictures and her sheet: same pose, camera,
   weight and feet.
5. **Animate it**: Video, Frames, 720p, 3 seconds, one output. Start is one
   end, End is the other. With only one picture use it for both, and ask
   for one whole rep and back.
6. **Look at every frame** (`clip.py LIFT --check`). If it is wrong, change
   the picture or the words and make it again. Don't patch frames.
7. Save the clip as `clips/<lift>.mp4` or `clips/<lift>_f.mp4` and its
   pictures in `stills/`, run `python tools/guides/clip.py <lift>`, and name
   the lift in `app/pubspec.yaml` and `app/lib/widgets/lift_guide.dart`.

The first 75 guides were made in Gemini (`farm.py`, `key_gif.py`) and are
being replaced. Gemini's own pictures for them are in `originals/`, all but
hip abduction's, which was lost.

## Which drawing model

Nano Banana 3 runs into a usage limit after a night's drawing; Nano Banana
2.1 is free too, has its own, and holds an edit just as well ("change nothing
else at all"). Drawings queue, so send all of a lift's at once. Look for a
line round the hip in the bottom position as well as the top, and for an eye
drawn on her blank face.

The muscles page's charts (`tools/body_map/chart*.jpg`) are the same two
bodies as the sheets: laid over each other, his overlap 99% and hers 98%.

An edit keeps the pose it is given: to change how far he bends, draw him
afresh from his sheet. Flow's pickers list what was used last first, so look
at both frames' thumbnails before paying, and search "Woman performing ..."
for hers ("Man performing" finds both).

When it won't draw a pose however it is asked (shoulders up in a shrug, the
bar in front of the neck), cut and shift the picture into that pose roughly,
upload it, and ask Flow to clean up the sketch without moving anything.
