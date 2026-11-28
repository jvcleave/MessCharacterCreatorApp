import MessUSDZImportKit
import RealityKit
import simd

/// Retarget CoMotion's absolute camera-space rotations onto Creator's USD reference rig.
struct RecordedRig: Sendable {
    let skeleton: USDZSkeleton
    let pelvis: Int
    let reference: [simd_float4x4]

    init(_ skeleton: USDZSkeleton) throws {
        let map = skeleton.coMotionJointMap
        guard map.version == 1, (1...128).contains(skeleton.joints.count),
              map.sourceIndices.count == skeleton.joints.count,
              map.sourceIndices.allSatisfy({ (-1..<24).contains($0) }),
              let pelvis = map.sourceIndices.firstIndex(of: 0),
              map.sourceIndices.lastIndex(of: 0) == pelvis,
              skeleton.worldTransform == matrix_identity_float4x4 else {
            throw ExportPlayerError.invalid("This Human needs a compatible version 1 CoMotion joint map.")
        }
        var world: [simd_float4x4] = []
        for (index, joint) in skeleton.joints.enumerated() {
            if let parent = joint.parent, !(0..<index).contains(parent) {
                throw ExportPlayerError.invalid("The Human has an invalid joint hierarchy.")
            }
            world.append((joint.parent.map { world[$0] } ?? matrix_identity_float4x4) * joint.localReferenceTransform)
        }
        self.skeleton = skeleton
        self.reference = world
        self.pelvis = pelvis
    }

    struct Pose: Sendable {
        let joints: [Transform]
        let rootOffset: SIMD3<Float>
    }

    @concurrent func pose(for motion: RecordedMotion, frame: Int) async throws -> Pose {
        try Task.checkCancellation()
        let joints = skeleton.joints
        guard let person = try motion.person(at: frame) else {
            return Pose(joints: joints.map { Transform(matrix: $0.localReferenceTransform) }, rootOffset: .zero)
        }
        // The recording stores rows of camera-space global rotations. Creator USD is already Y-up.
        let cameraToScene = simd_float3x3(diagonal: SIMD3<Float>(1, -1, -1))
        let values = person.values
        var rotations: [simd_float3x3] = []
        for start in stride(from: 0, to: 216, by: 9) {
            rotations.append(simd_float3x3(rows: [
                SIMD3(values[start], values[start + 1], values[start + 2]),
                SIMD3(values[start + 3], values[start + 4], values[start + 5]),
                SIMD3(values[start + 6], values[start + 7], values[start + 8])
            ]))
        }
        var world: [simd_float4x4] = []
        for (index, joint) in joints.enumerated() {
            var transform = (joint.parent.map { world[$0] } ?? matrix_identity_float4x4) * joint.localReferenceTransform
            let source = skeleton.coMotionJointMap.sourceIndices[index]
            if source >= 0 {
                let rotation = cameraToScene * rotations[source]
                for axis in 0..<3 {
                    let direction = reference[index][axis]
                    transform[axis] = SIMD4(rotation * SIMD3(direction.x, direction.y, direction.z), 0)
                }
            }
            world.append(transform)
        }
        let p = world[pelvis].columns.3
        let offset = RecordedMotion.registeredPelvis(person) - motion.origin - SIMD3(p.x, p.y, p.z)
        var local: [Transform] = []
        for (index, joint) in joints.enumerated() {
            var matrix = world[index]
            if let parent = joint.parent { matrix = world[parent].inverse * matrix }
            else { matrix.columns.3 += SIMD4(offset, 0) }
            local.append(Transform(matrix: matrix))
        }
        return Pose(joints: local, rootOffset: offset)
    }
}
