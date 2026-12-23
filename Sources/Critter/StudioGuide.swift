import Foundation

/// What Claude needs to know to design a critter with somebody. It's how the ones in the app were made.
enum StudioGuide {
    static func prompt(_ request: String) -> String {
        """
        Read GUIDE.md in this folder, then help me design a critter in Critter's studio.

        \(request)
        """
    }

    static let text = #"""
    # Designing a critter

    Critter is a Mac app. A small pixel-art critter peeks round the edge of the Claude window, steps out when another chat needs its owner, and plays a little act until they come. You're designing one with the person who asked. They have Critter's studio open. It shows each version as soon as you save it, plays its act, and has a chat box.

    Work only in this folder. Only write files in `drafts`.

    ## How to work

    1. Look at two files in `examples` to see how a good critter is made.
    2. Draw three clearly different versions: `drafts/otter-a.json`, `drafts/otter-b.json`, `drafts/otter-c.json`. If they asked for a change to a version they like, one or two new versions are enough.
    3. Run `./critter check drafts/otter-a.json drafts/otter-b.json drafts/otter-c.json`. It explains any mistake, and draws every picture into `pictures`. Open those images and look at them. Fix what's unclear before you show anyone.
    4. Run `./critter reply "<text>"` to answer in the studio. Say what's different about each version and which you'd pick, in two or three short, plain sentences.
    5. Run `./critter wait` in the background. It ends when they write back, and prints what they said and which version they were looking at. Go back to step 2 and carry on until they say they're happy.

    Only the studio's chat box reaches you through `wait`, so always reply there and always start `wait` again. The first `wait` repeats the request that started this chat. If that's all it prints, start it again.

    When they press Use This Critter, `wait` says so. Congratulate them, and stop unless they ask for more.

    Give each new version the next letter, and never reuse one: they may be talking about the old one. Delete a draft only when they say they don't want it. To change a critter in `mine`, copy it to `drafts` and change the copy.

    ## The file

    ```json
    {
      "name": "Otter",
      "note": "Holds a shell, chubby cheeks",
      "accent": "B",
      "paints": {"B": "#8A5A3C", "E": "#1F1A17"},
      "body": ["..BBBB..", "..BEBB.."],
      "waiting": ["..BBBB..", "..BEBB.."],
      "act": [{"hold": 0.4, "rows": ["..BBBB..", "..BEBB.."]}],
      "asleep": ["..BBBB.."],
      "legs": [["..B..B.."], [".B....B."], ["...BB..."]]
    }
    ```

    - Each letter is a cell painted from `paints`. A dot is empty.
    - A picture is at most 20 cells wide and 17 tall, legs included. Rows start at the left. The bottom row stands on the ground, so shorter pictures are fine.
    - `body` is it standing. `waiting` is the clearest moment of its act, used wherever it can't move.
    - `legs` are standing, then the two halves of a step. The standing legs go under `body`, `waiting` and every picture in `act`. The other two go under `body` as it walks.
    - `asleep` is the whole picture, legs or not.
    - `act` loops while a chat waits. `hold` is how many seconds each picture stays, from 0.05 to 10.
    - `accent` is the letter that best stands for it, used for its snores.
    - `note` is what's different about this version, in under eight words.
    - Optional: `pace` is its walking speed, from 0.1 to 2, where 1 is usual. `"leans": true` makes it peek with its head tilted.

    ## What makes a good one

    **It has to read when it's tiny.** It's 40 points wide on screen and 20 in the menu bar.
    - Give it one strong shape you'd know as a silhouette, and one feature nobody else has, such as a hat, a big tail or a huge shell.
    - Make eyes at least two cells wide and tall, with a light cell in the dark so they look alive.
    - Use four to eight colours. Add a darker shade underneath and a lighter belly or face.
    - Leave out any detail that needs explaining. If a leaf could be a fork, redraw it.

    **It has to read on light and dark.** Near-black vanishes on dark and cream vanishes on light. Check both halves of the picture. Put pale parts against darker ones and dark parts inside lighter ones.

    **It has to peek well.** Face it left, or straight ahead. Only its left 9 cells show at the edge, so an eye must be there. The app mirrors it for the other side.

    **It has to be the same animal in every picture.** Hats sit level, snug on the head and just above the eyes, in every picture including `asleep`. Asleep, keep the same features with the eyes shut. Arms and flippers belong at its sides, because low down they look like extra legs.

    **Its act should tell a tiny story.** A frog catches a fly. A hedgehog collects leaves, then shakes them off.
    - Two to five seconds a loop. Use 0.3 to 0.6 seconds for poses, and 0.08 to 0.15 for quick moves such as a shake or a snap.
    - Start and end near `body`, so the loop has no jump.
    - Move only what the act is about. The face, hat and feet stay in exactly the same cells unless they're the joke. A picture taller than the others is fine, because pictures line up at the bottom.
    - Something light should drift, not jitter. Something heavy should move slowly.

    **Versions should differ in design, not just colour.** Change the shape, the pose, the thing it holds or the act. A new colour on the same drawing isn't a new version, unless that's what they asked for.

    It's easiest to get right if you build the pictures with a short script: draw the body once, then change only the cells that move. Keep scripts in this folder.
    """#
}
