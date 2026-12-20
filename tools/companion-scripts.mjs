// Solo companion scripts (level format v2 `companion` block, designer hand-off LEVEL-FORMAT-companion.md).
// `frost` = jobs when Frost is the buddy (the player plays Flare); `flare` = jobs when Flare is the buddy.
// Tiles: x from the left, y from the top = the tile the hero stands in (same as spawns).
// Prototype levels: 1-1, 1-3, 2-4 (TASKS.md phase 1).

const near = (x, y, r) => ({ playerNear: { x, y, r } });

export const companionScripts = {
  '1-1': {
    version: 1,
    frost: [
      { id: 'fr1', do: 'usePower', at: { x: 7, y: 9 }, face: 'right', when: near(7, 9, 3), until: { event: 'waterFrozen' },
        say: 'frost.offerFreeze', hint: 'frost.hint.freeze', hintPoint: { x: 10, y: 10 } },
      { id: 'fr2', do: 'collectGem', gem: 0, optional: true, when: { after: ['fr1'] }, until: { gemCollected: 0 } },
      { id: 'fr3', do: 'goToDoor', when: { after: ['fr1'], playerPast: { x: 15 } }, until: { atDoor: true } },
    ],
    flare: [
      { id: 'fl1', do: 'waitAt', at: { x: 7, y: 9 }, face: 'right', when: near(7, 9, 3), until: { event: 'waterFrozen' },
        say: 'flare.waitFreeze', hint: 'flare.hint.playerFreeze', hintPoint: { x: 10, y: 10 } },
      { id: 'fl2', do: 'collectGem', gem: 1, optional: true, when: { after: ['fl1'] }, until: { gemCollected: 1 } },
      { id: 'fl3', do: 'usePower', at: { x: 14, y: 9 }, face: 'right', when: { after: ['fl1'] }, until: { event: 'iceMelted' },
        say: 'flare.offerMelt', hint: 'flare.hint.generic', hintPoint: { x: 15, y: 8 } },
      { id: 'fl4', do: 'goToDoor', when: { after: ['fl3'] }, until: { atDoor: true } },
    ],
  },
  '1-3': {
    version: 1,
    frost: [
      { id: 'fr0', do: 'waitAt', at: { x: 12, y: 9 }, face: 'left', until: { objectOn: 'lever1' },
        hint: 'frost.hint.lever', hintPoint: { x: 5, y: 9 } },
      { id: 'fr1', do: 'usePower', at: { x: 13, y: 9 }, face: 'right', when: { after: ['fr0'], ...near(13, 9, 3) }, until: { event: 'waterFrozen' },
        say: 'frost.offerFreeze', hint: 'frost.hint.freeze', hintPoint: { x: 16, y: 10 } },
      { id: 'fr2', do: 'collectGem', gem: 2, optional: true, when: { after: ['fr1'] }, until: { gemCollected: 2 } },
      { id: 'fr3', do: 'goToDoor', when: { after: ['fr1'] }, until: { atDoor: true } },
    ],
    flare: [
      { id: 'fl1', do: 'pullLever', target: 'lever1', at: { x: 5, y: 9 }, face: 'left', until: { objectOn: 'lever1' },
        say: 'flare.lever', hint: 'flare.hint.lever', hintPoint: { x: 5, y: 9 } },
      { id: 'fl2', do: 'collectGem', gem: 0, optional: true, when: { after: ['fl1'] }, until: { gemCollected: 0 } },
      { id: 'fl3', do: 'waitAt', at: { x: 13, y: 9 }, face: 'right', when: { after: ['fl1'] }, until: { event: 'waterFrozen' },
        say: 'flare.waitFreeze', hint: 'flare.hint.playerFreeze', hintPoint: { x: 16, y: 10 } },
      { id: 'fl4', do: 'goToDoor', when: { after: ['fl3'] }, until: { atDoor: true } },
    ],
  },
  // 2-4 Frozen Crossing: the designer's scripts, moved to the current coordinates (spawns 5/7, plate at 19,
  // water 9-13) plus the lift on the way back, which the original script did not cover.
  '2-4': {
    version: 1,
    frost: [
      { id: 'fr1', do: 'usePower', at: { x: 8, y: 7 }, face: 'right', when: near(7, 9, 3), until: { event: 'waterFrozen' },
        say: 'frost.offerFreeze', hint: 'frost.hint.freeze', hintPoint: { x: 11, y: 10 } },
      { id: 'fr2', do: 'collectGem', gem: 2, optional: true, when: { after: ['fr1'] }, until: { gemCollected: 2 } },
      { id: 'fr3', do: 'waitAt', at: { x: 15, y: 9 }, face: 'right', when: { after: ['fr1'], playerPast: { x: 14 } },
        until: { objectAt: { id: 'lift1', end: 'to' } }, say: 'frost.waitLift', hint: 'frost.hint.plate', hintPoint: { x: 19, y: 9 } },
      { id: 'fr3b', do: 'goTo', at: { x: 21, y: 9 }, when: { after: ['fr3'] }, until: near(22, 4, 3) },
      { id: 'fr4', do: 'collectGem', gem: 3, optional: true, when: near(22, 4, 3), until: { gemCollected: 3 } },
      { id: 'fr5', do: 'pullLever', target: 'lever1', at: { x: 21, y: 4 }, face: 'right', when: near(22, 4, 3), until: { objectOn: 'lever1' },
        say: 'frost.lever', hint: 'frost.hint.lever', hintPoint: { x: 22, y: 4 } },
      { id: 'fr7', do: 'goToDoor', when: { after: ['fr5'], ...near(6, 5, 4) }, until: { atDoor: true } },
      { id: 'fr6', do: 'usePower', at: { x: 14, y: 9 }, face: 'left', when: { after: ['fr5'], playerDirection: 'left', ...near(15, 9, 3) },
        until: { event: 'waterFrozen' }, say: 'frost.offerFreezeBack', hint: 'frost.hint.freeze', hintPoint: { x: 11, y: 10 } },
    ],
    flare: [
      { id: 'fl1', do: 'waitAt', at: { x: 6, y: 9 }, face: 'right', when: near(7, 9, 3), until: { event: 'waterFrozen' },
        say: 'flare.waitFreeze', hint: 'flare.hint.playerFreeze', hintPoint: { x: 11, y: 10 } },
      { id: 'fl2', do: 'collectGem', gem: 0, optional: true, when: { after: ['fl1'] }, until: { gemCollected: 0 } },
      { id: 'fl3', do: 'holdPlate', target: 'plate1', at: { x: 19, y: 9 }, when: { after: ['fl1'], playerPast: { x: 14 } },
        until: { playerPast: { x: 20 } }, say: 'flare.plateMine', hint: 'flare.hint.lift', hintPoint: { x: 17, y: 9 } },
      { id: 'fl4', do: 'collectGem', gem: 1, optional: true, when: near(22, 4, 3), until: { gemCollected: 1 } },
      { id: 'fl5', do: 'pullLever', target: 'lever1', at: { x: 21, y: 4 }, face: 'right', when: near(22, 4, 3), until: { objectOn: 'lever1' },
        say: 'flare.lever', hint: 'flare.hint.lever', hintPoint: { x: 22, y: 4 } },
      { id: 'fl6', do: 'holdPlate', target: 'plate1', at: { x: 19, y: 9 }, when: { after: ['fl5'] }, until: { playerPast: { x: 15, dir: 'left' } },
        say: 'flare.plateMine', hint: 'flare.hint.lift', hintPoint: { x: 17, y: 9 } },
      { id: 'fl8', do: 'goToDoor', when: { after: ['fl6'], ...near(6, 5, 4) }, until: { atDoor: true } },
      { id: 'fl7', do: 'waitAt', at: { x: 14, y: 9 }, face: 'left', when: { after: ['fl6'] }, until: { event: 'waterFrozen' },
        say: 'flare.waitFreeze', hint: 'flare.hint.playerFreeze', hintPoint: { x: 11, y: 10 } },
    ],
  },
};
