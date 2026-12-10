import Foundation

// MARK: - Pass 1: Course Map Extraction DTO

struct CourseMapExtractionDTO: Codable, Sendable {
    let obstacles: [CourseManifestItem]
}

// MARK: - Pass 2: Video Analysis DTO (matches required schema)

struct RunAnalysisResponseDTO: Codable, Sendable {
    let runSummary: String
    let obstacles: [ObstacleAnalysisDTO]
    let coaching: CoachingAnalysisDTO
}

struct ObstacleAnalysisDTO: Codable, Sendable {
    let sequenceNumber: Int
    let obstacleType: String
    let startSec: Double
    let endSec: Double
    let status: TrafficLightStatus
    let confidence: ConfidenceLevel
    let faultDetail: String?
    let handlingNote: String
}

struct CoachingAnalysisDTO: Codable, Sendable {
    let strengths: [TimestampedPoint]
    let topImprovements: [TimestampedPoint]
    let crossMechanics: String
    let cueTimingAndAudio: String
    let courseLineEfficiency: String
}

// MARK: - Gemini OpenAPI responseSchema Builders

enum GeminiResponseSchemas {
    static let courseMapSchema: [String: Any] = [
        "type": "OBJECT",
        "properties": [
            "obstacles": [
                "type": "ARRAY",
                "items": [
                    "type": "OBJECT",
                    "properties": [
                        "number": ["type": "INTEGER"],
                        "obstacleType": ["type": "STRING"],
                        "notes": ["type": "STRING"]
                    ],
                    "required": ["number", "obstacleType", "notes"]
                ]
            ]
        ],
        "required": ["obstacles"]
    ]

    static let runAnalysisSchema: [String: Any] = [
        "type": "OBJECT",
        "properties": [
            "runSummary": ["type": "STRING"],
            "obstacles": [
                "type": "ARRAY",
                "items": [
                    "type": "OBJECT",
                    "properties": [
                        "sequenceNumber": ["type": "INTEGER"],
                        "obstacleType": ["type": "STRING"],
                        "startSec": ["type": "NUMBER"],
                        "endSec": ["type": "NUMBER"],
                        "status": [
                            "type": "STRING",
                            "enum": ["green", "orange", "red"]
                        ],
                        "confidence": [
                            "type": "STRING",
                            "enum": ["high", "medium", "low"]
                        ],
                        "faultDetail": [
                            "type": "STRING",
                            "nullable": true
                        ],
                        "handlingNote": ["type": "STRING"]
                    ],
                    "required": [
                        "sequenceNumber",
                        "obstacleType",
                        "startSec",
                        "endSec",
                        "status",
                        "confidence",
                        "handlingNote"
                    ]
                ]
            ],
            "coaching": [
                "type": "OBJECT",
                "properties": [
                    "strengths": [
                        "type": "ARRAY",
                        "items": timestampedPointSchema
                    ],
                    "topImprovements": [
                        "type": "ARRAY",
                        "items": timestampedPointSchema
                    ],
                    "crossMechanics": ["type": "STRING"],
                    "cueTimingAndAudio": ["type": "STRING"],
                    "courseLineEfficiency": ["type": "STRING"]
                ],
                "required": [
                    "strengths",
                    "topImprovements",
                    "crossMechanics",
                    "cueTimingAndAudio",
                    "courseLineEfficiency"
                ]
            ]
        ],
        "required": ["runSummary", "obstacles", "coaching"]
    ]

    private static let timestampedPointSchema: [String: Any] = [
        "type": "OBJECT",
        "properties": [
            "title": ["type": "STRING"],
            "detail": ["type": "STRING"],
            "timestampSec": ["type": "NUMBER"]
        ],
        "required": ["title", "detail", "timestampSec"]
    ]
}
