// Generates the demo level as a Rojo model file, so the layout is reviewable text.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
// Rotation matrix, row by row: turned around Y, then tilted around Z. Degrees.
const turn = (yaw, roll) => {
  const [a, b] = [yaw, roll].map(degrees => degrees * Math.PI / 180), round = value => Math.round(value * 1e5) / 1e5 + 0
  return [Math.cos(a) * Math.cos(b), -Math.cos(a) * Math.sin(b), Math.sin(a), Math.sin(b), Math.cos(b), 0, -Math.sin(a) * Math.cos(b), Math.sin(a) * Math.sin(b), Math.cos(a)].map(round)
}
const part = (Name, Size, Position, Color, extra = {}, Children = []) => ({
  Name, ClassName: extra.ClassName ?? 'Part',
  // CFrame, not Position: place files do not store Position.
  Properties: { Size, CFrame: [...Position, ...turn(extra.Yaw ?? 0, extra.Roll ?? 0)], Color, Anchored: extra.Anchored ?? true, TopSurface: 'Smooth', Material: extra.Material ?? 'SmoothPlastic', ...(extra.Tags ? { Tags: { Tags: extra.Tags } } : {}), ...(extra.Properties ?? {}) },
  ...(extra.Attributes ? { attributes: extra.Attributes } : {}), Children
})
const prompt = (ActionText, ObjectText, HoldDuration = 0) => ({
  Name: 'Prompt', ClassName: 'ProximityPrompt', Properties: { ActionText, ObjectText, HoldDuration, RequiresLineOfSight: false, MaxActivationDistance: 12 }
})
// Scenery never collides, so it cannot change how a test plays.
const prop = (Name, Size, Position, Color, extra = {}, Children = []) => part(Name, Size, Position, Color, { ...extra, Properties: { CanCollide: false, CanQuery: false, CanTouch: false, ...extra.Properties } }, Children)
const glow = (Range, Brightness = 0.75) => ({ Name: 'Glow', ClassName: 'PointLight', Properties: { Color: [1, 0.84, 0.64], Range, Brightness, Shadows: false } })
const person = (Name, x, z, color, hair, face = 1) => ({
  Name, ClassName: 'Model', attributes: { Found: false }, Children: [
    part('HumanoidRootPart', [2, 2, 1], [x, 3, z], color, {}, [prompt('Talk', Name)]),
    part('Head', [1.2, 1.2, 1.2], [x, 4.6, z], [0.95, 0.8, 0.65]),
    ...[-0.5, 0.5].flatMap(side => [
      prop('Leg', [0.95, 1.5, 0.95], [x + side, 1.25, z], [0.2, 0.22, 0.3]),
      prop('Arm', [0.8, 1.9, 0.9], [x + side * 2.85, 3, z], [0.95, 0.8, 0.65]),
      prop('Eye', [0.14, 0.24, 0.06], [x + side * 0.55, 4.65, z + 0.61 * face], [0.1, 0.1, 0.12])
    ]),
    prop('Hair', [1.35, 0.45, 1.35], [x, 5.2, z], hair), prop('HairBack', [1.35, 0.9, 0.3], [x, 4.8, z - 0.55 * face], hair),
    { Name: 'Humanoid', ClassName: 'Humanoid', Properties: { DisplayName: Name, RigType: 'R6', RequiresNeck: false } }
  ]
})
const WOOD = [0.42, 0.27, 0.17], CREAM = [0.87, 0.8, 0.68], LEAF = [0.22, 0.4, 0.27]
const lamp = (x, z) => [
  prop('LampPost', [0.4, 6, 0.4], [x, 3.5, z], [0.16, 0.17, 0.2], { Material: 'Metal' }),
  prop('LampLight', [1, 1.2, 1], [x, 7, z], [1, 0.8, 0.5], { Material: 'Neon' }, [glow(22)]),
  prop('LampCap', [1.4, 0.3, 1.4], [x, 7.75, z], [0.16, 0.17, 0.2], { Material: 'Metal' })
]
const tree = (x, z, scale, yaw) => [
  prop('Trunk', [1.2 * scale, 6 * scale, 1.2 * scale], [x, 3 * scale, z], WOOD, { Material: 'Wood' }),
  prop('Leaves', [7 * scale, 4 * scale, 7 * scale], [x, 7 * scale, z], LEAF, { Material: 'Grass', Yaw: yaw }),
  prop('LeavesTop', [4.6 * scale, 3.4 * scale, 4.6 * scale], [x, 10 * scale, z], [0.27, 0.48, 0.31], { Material: 'Grass', Yaw: yaw + 35 })
]
const window = (x, z) => [
  prop('WindowGlass', [4, 3.6, 1.15], [x, 6, z], [1, 0.79, 0.46], { Material: 'Neon', Properties: { Transparency: 0.15 } }, [glow(12, 0.4)]),
  prop('WindowBar', [0.3, 3.8, 1.35], [x, 6, z], CREAM), prop('WindowBar', [4.2, 0.3, 1.35], [x, 6, z], CREAM),
  prop('WindowSill', [4.8, 0.35, 2], [x, 4, z], WOOD, { Material: 'Wood' })
]
const scenery = [
  // Outside: a path, lamps, trees and a fence.
  ...[0, 1, 2, 3].map(i => prop('PathStone', [6.5 - (i % 2), 0.2, 3.2], [(i % 2) * 0.5 - 0.2, 0.52, 24 - i * 3.8], [0.56, 0.54, 0.52], { Material: 'Slate', Yaw: i % 2 ? 4 : -3 })),
  ...lamp(-6.5, 14), ...lamp(6.5, 14), ...lamp(20, 18), ...lamp(36.5, 18),
  ...tree(-32, 14, 1.2, 10), ...tree(-28, 34, 0.9, 50), ...tree(44, 6, 1.3, 25), ...tree(42, -14, 1, 70), ...tree(-34, -14, 1.4, 40), ...tree(-8, -44, 1.5, 15), ...tree(18, -46, 1.2, 60),
  ...Array.from({ length: 6 }, (_, i) => prop('FencePost', [0.6, 3.6, 0.6], [35.8 + i * 3, 2.2, 14], WOOD, { Material: 'Wood' })),
  prop('FenceRail', [15.5, 0.4, 0.3], [43.4, 3.2, 14], WOOD, { Material: 'Wood' }), prop('FenceRail', [15.5, 0.4, 0.3], [43.4, 1.9, 14], WOOD, { Material: 'Wood' }),
  prop('GatePillar', [1.4, 9.5, 1.6], [20.6, 5, 14], [0.5, 0.48, 0.47], { Material: 'Cobblestone' }), prop('GatePillar', [1.4, 9.5, 1.6], [35.4, 5, 14], [0.5, 0.48, 0.47], { Material: 'Cobblestone' }),
  // The house, open at the top so the rooms can be seen from above.
  prop('Planks', [40, 0.12, 38], [0, 0.54, -9], [0.55, 0.38, 0.25], { Material: 'WoodPlanks' }),
  prop('Rug', [13, 0.08, 10], [0, 0.62, -10], [0.47, 0.24, 0.3], { Material: 'Fabric' }), prop('RugInner', [11, 0.1, 8], [0, 0.62, -10], [0.78, 0.6, 0.42], { Material: 'Fabric' }),
  prop('BackWall', [41, 10, 1], [0, 5.5, -28.5], CREAM), prop('SideWall', [1, 10, 39], [-20.5, 5.5, -9.5], CREAM), prop('SideWall', [1, 10, 39], [20.5, 5.5, -9.5], CREAM),
  prop('Trim', [41.6, 0.6, 1.5], [0, 10.7, -28.5], WOOD, { Material: 'Wood' }), prop('Trim', [1.5, 0.6, 39.6], [-20.5, 10.7, -9.5], WOOD, { Material: 'Wood' }), prop('Trim', [1.5, 0.6, 39.6], [20.5, 10.7, -9.5], WOOD, { Material: 'Wood' }),
  prop('Trim', [41.6, 0.6, 1.5], [0, 10.7, 10], WOOD, { Material: 'Wood' }),
  prop('DoorFrame', [0.7, 10.2, 1.4], [-4.3, 5.6, 10], WOOD, { Material: 'Wood' }), prop('DoorFrame', [0.7, 10.2, 1.4], [4.3, 5.6, 10], WOOD, { Material: 'Wood' }),
  ...window(-12, 10), ...window(12, 10), ...window(0, -28.5),
  prop('WardrobeDoor', [1.7, 6.2, 0.2], [-15, 4.1, -12.95], [0.52, 0.35, 0.22], { Material: 'Wood' }), prop('WardrobeDoor', [1.7, 6.2, 0.2], [-13, 4.1, -12.95], [0.52, 0.35, 0.22], { Material: 'Wood' }),
  prop('CurtainRail', [7.4, 0.25, 0.25], [14, 8.7, -14], [0.75, 0.6, 0.35], { Material: 'Metal' }),
  prop('TableCloth', [6.3, 0.15, 4.3], [0, 3.56, -20], [0.85, 0.84, 0.8], { Material: 'Fabric' }), prop('TableLamp', [0.8, 1.2, 0.8], [0, 4.2, -20], [1, 0.8, 0.5], { Material: 'Neon' }, [glow(26, 1)]),
  ...[-8.5, 8.5].flatMap(x => [prop('BedBase', [4.4, 1.4, 7.5], [x, 1.3, -23.8], WOOD, { Material: 'Wood' }), prop('Blanket', [4.5, 0.5, 5], [x, 2.2, -22.6], x < 0 ? [0.8, 0.47, 0.25] : [0.33, 0.55, 0.72], { Material: 'Fabric' }), prop('Pillow', [3, 0.6, 1.6], [x, 2.3, -26.4], [0.95, 0.94, 0.9], { Material: 'Fabric' })])
]
const wall = (Name, Size, Position) => part(Name, Size, Position, CREAM)
const demo = {
  ClassName: 'Folder',
  Children: [
    part('Floor', [120, 1, 120], [0, 0, 0], [0.36, 0.45, 0.36], { Material: 'Grass' }),
    part('Spawn', [8, 1, 8], [0, 0.6, 30], [0.3, 0.32, 0.36], { ClassName: 'SpawnLocation', Properties: { Neutral: true, Duration: 0 } }),
    wall('WallLeft', [16, 10, 1], [-12, 5.5, 10]), wall('WallRight', [16, 10, 1], [12, 5.5, 10]),
    part('Door', [8, 10, 1], [0, 5.5, 10], [0.45, 0.28, 0.16], { Material: 'Wood', Attributes: { Open: false }, Tags: ['Door'] }, [prompt('Open', 'Door', 0.2)]),
    part('Button', [2, 1, 2], [10, 1, 24], [0.8, 0.2, 0.2], { Attributes: { Pressed: false } }, [prompt('Press', 'Button')]),
    part('Lantern', [1, 2, 1], [-10, 1.5, 24], [0.95, 0.72, 0.36], { Material: 'Neon' }, [glow(10), prompt('Take', 'Lantern')]),
    person('Keeper', -16, 28, [0.25, 0.35, 0.6], [0.75, 0.74, 0.72]),
    part('Checkpoint', [6, 0.4, 6], [0, 0.7, -4], [0.3, 0.7, 0.75], { Attributes: { Reached: false } }),
    part('PlateA', [5, 0.4, 5], [22, 0.7, 24], [0.6, 0.5, 0.8], { Attributes: { Occupied: false } }),
    part('PlateB', [5, 0.4, 5], [34, 0.7, 24], [0.6, 0.5, 0.8], { Attributes: { Occupied: false } }),
    part('Gate', [14, 8, 1], [28, 4.5, 14], [0.4, 0.4, 0.45], { Material: 'Metal', Attributes: { Open: false } }),
    { Name: 'HidingPlaces', ClassName: 'Folder', Children: [
      part('Wardrobe', [4, 7, 2], [-14, 4, -14], [0.4, 0.26, 0.16], { Material: 'Wood' }, [prompt('Look inside', 'Wardrobe')]),
      part('Curtains', [6, 8, 0.6], [14, 4.5, -14], [0.5, 0.2, 0.25], { Material: 'Fabric' }, [prompt('Look behind', 'Curtains')]),
      part('Table', [6, 3, 4], [0, 2, -20], [0.5, 0.35, 0.22], { Material: 'Wood' }, [prompt('Look under', 'Table')])
    ] },
    { Name: 'Children', ClassName: 'Folder', Children: [person('Robin', -14, -18, [0.85, 0.5, 0.2], [0.33, 0.19, 0.11]), person('Sky', 14, -18, [0.35, 0.65, 0.8], [0.16, 0.12, 0.12])] },
    { Name: 'Scenery', ClassName: 'Folder', Children: scenery }
  ]
}
fs.writeFileSync(path.join(root, 'examples/demo/world/Demo.model.json'), JSON.stringify(demo, null, 2) + '\n')
