# Making a lift's guide

Every guide shows the same two people, the man and the woman in `sheets/`,
as a muscle map: thin black outlines round flat, closed muscle shapes, white
inside, and only the muscles the lift counts toward filled red-orange. They
are made in Google Flow: pictures are free (there is a limit on how many at a
time), and a clip costs 9 credits.

A clip only keeps its lines steady when both of its ends have the same ones.
Drawn one at a time they never do, so **both ends are drawn together, on one
square sheet**:

1. **Settle the two positions** from the lift's steps in
   `core/programs/form.json`: which way he faces, where every joint and the
   weight are at each end. Paste the two side by side on a square picture,
   feet on the same line. Old stills or a rough sketch will do: only the pose
   is taken from them.
2. **Draw his sheet**, in image mode, 1:1: "Anatomy diagram for an exercise
   guide. Redraw both figures as a flat muscle map", with the muscles that are
   red-orange named, everything else white, the same muscle shapes in both
   figures, no fibres, no loose lines, no shading. One of the muscle map
   stills here goes in as the second picture, for the style.
3. **Compare the two figures shape for shape**, at full size, before anything
   is paid for. A shape in one and not in the other will flicker. Fix small
   things in an image editor: wipe a loose line, whiten a muscle the lift
   doesn't count, close an outline.
4. **Draw her sheet from his**: "Redraw the first picture with the female body
   of the second picture: narrower shoulders and waist, clearly slimmer arms,
   thighs and calves. Both figures keep exactly the poses, places, feet,
   equipment and muscle shapes of the first picture, line for line." Drawn
   from her own old pictures she gets other lines than his.
5. **Cut each sheet into two 768 by 1376 pictures** and lay them over each
   other. What doesn't move in the lift (the feet, a bench, a machine) must
   land on the same pixels, and a plate must be the same size in both: paste
   one over the other.
6. **Animate it**: Video, Frames, 9:16, 720p, 3 seconds, one output. Start is
   one end, End is the other. Say the one movement, what stays still, and
   "every muscle shape stays a solid, steady outline that moves with the body;
   none appear, vanish, flicker or change colour". Check the shape and the
   price every time: switching from pictures to video can leave it at 16:9.
7. **Look at every frame** (`clip.py LIFT --check`). If it is wrong, change
   the picture or the words and make it again. Don't patch frames.
8. Save the clip as `clips/<lift>.mp4` or `clips/<lift>_f.mp4` and its
   pictures in `stills/`, run `python tools/guides/clip.py <lift>`, and name
   the lift in `app/pubspec.yaml` and `app/lib/widgets/lift_guide.dart`.

His and hers change together: never leave one lift in two styles.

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
