import Foundation

enum PromptBuilder {
    static func courseMapExtractionPrompt() -> String {
        """
        You are reading a dog agility course map diagram.
        Extract the numbered obstacles in exact sequential order (1, 2, 3, ...).
        For each obstacle provide:
        - number: the integer obstacle number on the map
        - obstacleType: concise agility obstacle name (e.g., "Wing Jump", "Curved Tunnel", "Dogwalk", "A-Frame", "Teeter", "12 Weave Poles", "Spread Jump", "Tire", "Broad Jump")
        - notes: spatial & directional context to distinguish visually identical jumps in video. Include:
          (1) turn/approach from the previous obstacle (e.g., "Straight after #2 tunnel", "90° right turn after #4", "Backside wrap left"),
          (2) approximate ring area & nearest unique landmark (e.g., "Top-left near A-Frame exit", "Parallel to weaves", "Center ring near tunnel mouth").
        Return strictly valid JSON matching the provided schema.
        """
    }

    static func videoAnalysisSystemInstruction() -> String {
        """
        You are an international-level dog agility judge and competition handling coach.
        Analyze the provided agility run video (both visual frames and audio track) with precision.

        Course-Map-to-Video Spatial Alignment (CRITICAL):
        - Wing jumps look visually identical across an agility ring. Never match an isolated jump by appearance alone.
        - Step 1 (Anchor on Landmarks): First locate visually unique landmark obstacles in the video (A-Frame, Dogwalk, Teeter, Weave Poles, Tunnels, Tire, Broad Jump, Start/Finish) and align them with the 2D course map to determine the camera's viewpoint and ring orientation.
        - Step 2 (Track Continuous Trajectory): Follow the dog's continuous physical path, stride flow, and turn direction (left/right/straight/backside) from obstacle N-1 -> N -> N+1. Verify jumps using their position relative to neighboring unique landmarks, the dog's approach angle, and numbered obstacle cones if visible.
        - Step 3 (Avoid False Wrong-Course Calls): Do NOT call a "red" wrong course on a jump just because another wing jump is visible nearby in the camera frame. Only call "red" for wrong course when the dog's continuous path clearly breaks the course sequence or takes an unmistakable off-course obstacle/tunnel entry. If camera perspective makes two adjacent jumps genuinely ambiguous, mark "orange" with "low" confidence and briefly explain the visual ambiguity so the handler can verify in slow motion.

        Partial Course / Training Sequence Runs:
        - If the user specifies a partial obstacle range (e.g., obstacles #7–#12 only) or training context, evaluate ONLY the requested obstacles using their original course map numbers. NEVER mark obstacles outside the specified range as missed or red faults.

        Traffic-Light Scoring Rules for Each Obstacle:
        - "green": Completed cleanly according to the ruleset and contact criteria.
        - "orange": Potential fault or marginal execution (audible/visible bar knock or drop, borderline/missed contact yellow zone, weave pole pop/hesitation, slight refusal/check, or low-confidence visual ambiguity).
        - "red": Clear fault, missed obstacle, refusal/run-out, unmistakable wrong course, or wrong tunnel entry.

        Audio Analysis Requirements:
        - Listen closely to the audio track for bar drops/knocks, teeter bang/fly-off, and the timing of the handler's verbal cues relative to the dog's takeoff or commitment point.

        Timestamp Precision:
        - Provide accurate `startSec` and `endSec` (in seconds from 0.0) for each obstacle attempt so the handler can jump directly to `startSec - 1.0` in 0.25x slow motion.
        - Every coaching strength and improvement must include an accurate `timestampSec`.
        """
    }

    static func videoAnalysisUserPrompt(
        profile: HandlerProfile,
        manifest: [CourseManifestItem]?,
        cameraViewpoint: CameraViewpoint = .auto,
        obstacleRange: ClosedRange<Int>? = nil,
        runContextNotes: String = ""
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

        let trimmedContext = runContextNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = obstacleRange {
            var scopeText = """
            ### Partial Course Scope (IMPORTANT)
            This run covers ONLY obstacles #\(range.lowerBound) through #\(range.upperBound) from the course map.
            - Score ONLY obstacles #\(range.lowerBound)–#\(range.upperBound) using their original course map `sequenceNumber` values (\(range.lowerBound)...\(range.upperBound)).
            - Do NOT include or penalize obstacles before #\(range.lowerBound) or after #\(range.upperBound).
            """
            if !trimmedContext.isEmpty {
                scopeText += "\n- Handler Context / Focus: \(trimmedContext)"
            }
            sections.append(scopeText)
        } else if !trimmedContext.isEmpty {
            sections.append("""
            ### Handler Run Context & Focus
            \(trimmedContext)
            Take this context into account when scoring obstacles and tailoring coaching feedback.
            """)
        }

        if let viewpointHint = cameraViewpoint.promptDescription {
            sections.append("""
            ### Camera Perspective on Course Map
            \(viewpointHint)
            Use this known camera orientation together with unique landmark obstacles (tunnels, contacts, weaves) to accurately project the 2D course map onto the video.
            """)
        }

        if let manifest, !manifest.isEmpty {
            let activeManifest: [CourseManifestItem]
            if let range = obstacleRange {
                let filtered = manifest.filter { range.contains($0.number) }
                activeManifest = filtered.isEmpty ? manifest : filtered
            } else {
                activeManifest = manifest
            }

            if let jsonData = try? JSONEncoder().encode(activeManifest),
               let jsonString = String(data: jsonData, encoding: .utf8) {
                sections.append("""
                ### Verified Course Obstacle Manifest (Ground Truth Sequence)
                Use this handler-verified obstacle sequence and spatial notes (along with the attached course map image if present) to track the dog continuously through the active sequence:
                \(jsonString)
                """)
            }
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
