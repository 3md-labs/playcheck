// Generates the demo level as a Rojo model file, so the layout is reviewable text.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const root = path.join(path.dirname(fileURLToPath(import.meta.url)), '..')
const part = (Name, Size, Position, Color, extra = {}, Children = []) => ({
  Name, ClassName: extra.ClassName ?? 'Part',
  // CFrame, not Position: place files do not store Position.
  Properties: { Size, CFrame: [...Position, 1, 0, 0, 0, 1, 0, 0, 0, 1], Color, Anchored: extra.Anchored ?? true, TopSurface: 'Smooth', Material: extra.Material ?? 'SmoothPlastic', ...(extra.Tags ? { Tags: { Tags: extra.Tags } } : {}), ...(extra.Properties ?? {}) },
  ...(extra.Attributes ? { attributes: extra.Attributes } : {}), Children
})
const prompt = (ActionText, ObjectText, HoldDuration = 0) => ({
  Name: 'Prompt', ClassName: 'ProximityPrompt', Properties: { ActionText, ObjectText, HoldDuration, RequiresLineOfSight: false, MaxActivationDistance: 12 }
})
const person = (Name, x, z, color) => ({
  Name, ClassName: 'Model', attributes: { Found: false }, Children: [
    part('HumanoidRootPart', [2, 2, 1], [x, 3, z], color, {}, [prompt('Talk', Name)]),
    part('Head', [1.2, 1.2, 1.2], [x, 4.6, z], [0.95, 0.8, 0.65]),
    { Name: 'Humanoid', ClassName: 'Humanoid', Properties: { DisplayName: Name, RigType: 'R6', RequiresNeck: false } }
  ]
})
const wall = (Name, Size, Position) => part(Name, Size, Position, [0.72, 0.7, 0.66])
const demo = {
  ClassName: 'Folder',
  Children: [
    part('Floor', [120, 1, 120], [0, 0, 0], [0.36, 0.45, 0.36], { Material: 'Grass' }),
    part('Spawn', [8, 1, 8], [0, 0.6, 30], [0.3, 0.32, 0.36], { ClassName: 'SpawnLocation', Properties: { Neutral: true, Duration: 0 } }),
    wall('WallLeft', [16, 10, 1], [-12, 5.5, 10]), wall('WallRight', [16, 10, 1], [12, 5.5, 10]),
    part('Door', [8, 10, 1], [0, 5.5, 10], [0.45, 0.28, 0.16], { Material: 'Wood', Attributes: { Open: false }, Tags: ['Door'] }, [prompt('Open', 'Door', 0.2)]),
    part('Button', [2, 1, 2], [10, 1, 24], [0.8, 0.2, 0.2], { Attributes: { Pressed: false } }, [prompt('Press', 'Button')]),
    part('Lantern', [1, 2, 1], [-10, 1.5, 24], [0.95, 0.75, 0.3], { Material: 'Neon' }, [prompt('Take', 'Lantern')]),
    person('Keeper', -16, 28, [0.25, 0.35, 0.6]),
    part('Checkpoint', [6, 0.4, 6], [0, 0.7, -4], [0.3, 0.7, 0.75], { Attributes: { Reached: false } }),
    part('PlateA', [5, 0.4, 5], [22, 0.7, 24], [0.6, 0.5, 0.8], { Attributes: { Occupied: false } }),
    part('PlateB', [5, 0.4, 5], [34, 0.7, 24], [0.6, 0.5, 0.8], { Attributes: { Occupied: false } }),
    part('Gate', [14, 8, 1], [28, 4.5, 14], [0.4, 0.4, 0.45], { Material: 'Metal', Attributes: { Open: false } }),
    { Name: 'HidingPlaces', ClassName: 'Folder', Children: [
      part('Wardrobe', [4, 7, 2], [-14, 4, -14], [0.4, 0.26, 0.16], { Material: 'Wood' }, [prompt('Look inside', 'Wardrobe')]),
      part('Curtains', [6, 8, 0.6], [14, 4.5, -14], [0.5, 0.2, 0.25], { Material: 'Fabric' }, [prompt('Look behind', 'Curtains')]),
      part('Table', [6, 3, 4], [0, 2, -20], [0.5, 0.35, 0.22], { Material: 'Wood' }, [prompt('Look under', 'Table')])
    ] },
    { Name: 'Children', ClassName: 'Folder', Children: [person('Robin', -14, -18, [0.85, 0.5, 0.2]), person('Sky', 14, -18, [0.35, 0.65, 0.8])] }
  ]
}
fs.writeFileSync(path.join(root, 'examples/demo/world/Demo.model.json'), JSON.stringify(demo, null, 2) + '\n')
