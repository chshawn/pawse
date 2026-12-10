import Foundation

enum PromptBuilder {
    static func courseMapExtractionPrompt() -> String {
        """
        You are reading a dog agility course map diagram.
        Extract the numbered obstacles in exact sequential order (1, 2, 3, ...).
        For each obstacle provide:
        - number: the integer obstacle number on the map
        - obstacleType: concise agility obstacle name (e.g., "Wing Jump", "Curved Tunnel", "Dogwalk", "A-Frame", "Teeter", "12 Weave Poles", "Spread Jump", "Tire", "Broad Jump")
        - notes: brief directional/handling note if visible on the map (e.g., "Wrap left", "Backside", "Tunnel discrimination", or empty string if standard)
        Return strictly valid JSON matching the provided schema.
        """
    }

    static func videoAnalysisSystemInstruction() -> String {
        """
        You are an international-level dog agility judge and competition handling coach.
        Analyze the provided agility run video (both visual frames and audio track) with precision.

        Traffic-Light Scoring Rules for Each Obstacle:
        - "green": Completed cleanly according to the ruleset and contact criteria.
        - "orange": Potential fault or marginal execution (audible/visible bar knock or drop, borderline/missed contact yellow zone, weave pole pop/hesitation, slight refusal/check).
        - "red": Clear fault, missed obstacle, refusal/run-out, wrong course, or wrong tunnel entry.

        Audio Analysis Requirements:
        - Listen closely to the audio track for bar drops/knocks, teeter bang/fly-off, and the timing of the handler's verbal cues relative to the dog's takeoff or commitment point.

        Timestamp Precision:
        - Provide accurate `startSec` and `endSec` (in seconds from 0.0) for each obstacle attempt so the handler can jump directly to `startSec - 1.0` in 0.25x slow motion.
        - Every coaching strength and improvement must include an accurate `timestampSec`.
        """
    }

    static func videoAnalysisUserPrompt(
        profile: HandlerProfile,
        manifest: [CourseManifestItem]?
    ) -> String {
        var sections: [String] = []

        var profileText = """
        ### Handler & Dog Profile
        - Dog Name: \(profile.dogName.isEmpty ? "Unnamed" : profile.dogName)
        - Height Class: \(profile.dogHeightClass.rawValue)
        - Speed Profile: \(profile.dogSpeedProfile.rawValue)
        - Contact Criteria: \(profile.contactCriteria.rawValue)
        - Handling System: \(profile.handlingSystem.rawValue)
        - Organization Ruleset: \(profile.ruleset.rawValue)
        """
        if !profile.customHandlingNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            profileText += "\n- Custom Handling Notes: \(profile.customHandlingNotes)"
        }
        sections.append(profileText)

        if let manifest, !manifest.isEmpty,
           let jsonData = try? JSONEncoder().encode(manifest),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            sections.append("""
            ### Verified Course Obstacle Manifest (Ground Truth Sequence)
            Use this handler-verified obstacle sequence (and the attached course map image if present) to score every obstacle in order and detect wrong courses, skipped obstacles, or wrong tunnel entries:
            \(jsonString)
            """)
        } else {
            sections.append("""
            ### Course Sequence
            No course map was provided. Infer the sequential obstacles directly from the run video, numbering them 1, 2, 3, ... in order of execution.
            """)
        }

        sections.append("""
        ### Output Instructions
        Return strictly valid JSON conforming to the responseSchema.
        - Keep `handlingNote` concise (1–2 sentences) and specific to the handler's system (\(profile.handlingSystem.rawValue)).
        - Set `faultDetail` to `null` for clean (`green`) obstacles, or a concise description of the fault for `orange`/`red` obstacles.
        - In `coaching`, provide specific, competition-level feedback on cross mechanics (front/rear/blind crosses, deceleration, shoulder alignment), verbal vs. physical cue timing (using the audio track), and course line efficiency.
        """)

        return sections.joined(separator: "\n\n")
    }
}
