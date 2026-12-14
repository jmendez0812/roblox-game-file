# Gameplay storyboard

What a player sees and does. None of these scenes are built yet. Scenes 1 and 2, with paint
only, are the target of [sprint 1](DEVELOPMENT_ROADMAP.md#sprint-1-first-vertical-slice-done-2026-12-13).

## Scene 1: the garage

The player spawns facing a dark, modern garage with a Hoshi RS under warm spotlights. A prompt
on the car reads **Customize**.

## Scene 2: customization

The camera glides from the player to the car. The interface frames it:

```
+--------------------------------------------------------------+
|  THEME: Midnight Street Racing      04:32        PlayerName  |
+----------+------------------------------------+--------------+
| Paint    |                                    |  Options     |
| Wheels   |                                    |  [ ] [ ] [ ] |
| Spoiler  |        the car, live in 3D         |  [ ] [ ] [ ] |
| Body kit |                                    |              |
| Stance   |                                    |  Finish  v   |
+----------+------------------------------------+--------------+
|  Budget 7,400 / 10,000     Undo    Reset         CONFIRM     |
+--------------------------------------------------------------+
```

- Dragging rotates the car. Scroll, pinch or triggers zoom.
- Choosing an option previews it at once. Over-budget options say why they are unavailable.
- Outside a match, the theme and timer are hidden.
- On phones, categories become a bottom strip and options a short panel above it, so the car
  stays visible.

## Scene 3: theme reveal

The arena lights drop. The theme name lands with its description and a hint of its environment.

## Scene 4: vehicle selection

Eligible vehicles are shown as large cards. If time runs out, the server picks an eligible one.

## Scene 5: five minutes to build

Scene 2 with the theme, clock and budget active. The clock becomes prominent in the last 30
seconds. When time runs out, the current valid build is submitted automatically.

## Scene 6: showcase

Cars are presented one at a time for 12 seconds:

1. Wide establishing shot as the spotlights come on.
2. Front three-quarter view, with player, vehicle and build name.
3. Smooth orbit.
4. Side profile.
5. Rear three-quarter view.
6. Final hero shot.

Lighting follows the theme: blue and purple for midnight street, natural light for off-road.

## Scene 7: voting

After each group of up to six, each car appears as a card with three rows of five large
buttons. The player's own car is shown but cannot be rated. Scores stay hidden.

## Scene 8: results

Third, second, then first are revealed on a podium, with the winner getting a short hero shot.
Every player then sees their own score, coins and XP.

## Scene 9: back to the garage

The player's normal camera returns. The choices are another match, the garage, or the car meet.

## Scene 10: car meet

Evening light over a parking area. Players park in display bays, walk around each other's cars,
inspect builds and vote for a featured car if they want to.

## When things go wrong

| Situation | What the player sees |
| --- | --- |
| Joins mid-match | Spectates, then joins the next match |
| Someone leaves during customization | Match continues without them |
| Someone leaves during the showcase | Their car is skipped and the camera moves on |
| Too few players remain | Match ends early, participants get the participation reward |
| Too few votes to rank fairly | Match says so, everyone gets the participation reward |
