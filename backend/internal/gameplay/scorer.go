package gameplay

import (
	"encoding/json"
	"math"
)

// ScoreEvaluation is the backend's authoritative evaluation of one mini-game result.
type ScoreEvaluation struct {
	ComputedScore int16
	IsValid       bool
	Flags         []string
}

// EvaluateGameResult validates duration/evidence bounds and recomputes a 0..20 score
// from compact JSONB evidence wherever practical. It flags implausible submissions
// instead of blindly trusting client-reported totals.
func EvaluateGameResult(slug string, clientScore *int16, durationMs int32, evidence json.RawMessage, config json.RawMessage) ScoreEvaluation {
	var flags []string

	ev := map[string]any{}
	if len(evidence) > 0 {
		if err := json.Unmarshal(evidence, &ev); err != nil {
			flags = append(flags, "invalid_evidence_json")
		}
	}

	cfg := map[string]any{}
	if len(config) > 0 {
		_ = json.Unmarshal(config, &cfg)
	}

	minDuration := int32(500)
	if v, ok := asFloat(cfg["min_duration_ms"]); ok && v > 0 {
		minDuration = int32(v)
	}

	if durationMs < minDuration {
		flags = append(flags, "duration_below_minimum")
	}

	computed := recomputeByGame(slug, ev)
	if computed < 0 {
		// No structured evidence fields provided; cannot independently verify.
		flags = append(flags, "missing_verifiable_evidence")
		if clientScore != nil {
			computed = clampScore(*clientScore)
		} else {
			computed = 0
		}
	}

	if clientScore != nil {
		if *clientScore < 0 || *clientScore > 20 {
			flags = append(flags, "client_score_out_of_bounds")
		} else if absInt16(*clientScore-computed) > 1 {
			flags = append(flags, "score_evidence_mismatch")
		}
	}

	isValid := len(flags) == 0
	return ScoreEvaluation{
		ComputedScore: clampScore(computed),
		IsValid:       isValid,
		Flags:         flags,
	}
}

// recomputeByGame returns -1 if the submitted evidence lacks verifiable fields.
func recomputeByGame(slug string, ev map[string]any) int16 {
	// Direct accuracy ratio (0.0..1.0) works for precision/memory games.
	if acc, ok := asFloat(ev["accuracy"]); ok {
		return ratioToScore(acc)
	}

	switch slug {
	case "perfect-circle":
		if roundness, ok := asFloat(ev["roundness"]); ok {
			return ratioToScore(roundness)
		}
	case "reflex-tap":
		if reactionMs, ok := asFloat(ev["median_reaction_ms"]); ok {
			falseStarts, _ := asFloat(ev["false_starts"])
			raw := 20.0 * (1.0 - (reactionMs-200.0)/500.0)
			raw -= falseStarts * 2.0
			return clampScore(int16(math.Round(raw)))
		}
		if avgMs, ok := asFloat(ev["avg_reaction_ms"]); ok {
			falseStarts, _ := asFloat(ev["false_starts"])
			// 200ms -> 20pts, linear falloff to 700ms -> 0pts, -2 pts per false start.
			raw := 20.0 * (1.0 - (avgMs-200.0)/500.0)
			raw -= falseStarts * 2.0
			return clampScore(int16(math.Round(raw)))
		}
	case "blind-draw":
		if overlap, ok := asFloat(ev["path_similarity"]); ok {
			return ratioToScore(overlap)
		}
	case "count", "color-sequence", "mental-rotation", "track":
		if correct, okC := asFloat(ev["correct"]); okC {
			if total, okT := asFloat(ev["total"]); okT && total > 0 {
				return ratioToScore(correct / total)
			}
		}
	case "angle":
		if errDeg, ok := asFloat(ev["avg_error_deg"]); ok {
			// 0 deg -> 20pts, >=25 deg -> 0pts.
			raw := 20.0 * (1.0 - errDeg/25.0)
			return clampScore(int16(math.Round(raw)))
		}
	case "tempo":
		if errMs, ok := asFloat(ev["avg_timing_error_ms"]); ok {
			// 0ms -> 20pts, >=250ms -> 0pts.
			raw := 20.0 * (1.0 - errMs/250.0)
			return clampScore(int16(math.Round(raw)))
		}
	case "split":
		if errRatio, ok := asFloat(ev["avg_ratio_error"]); ok {
			// 0.0 -> 20pts, >=0.25 -> 0pts.
			raw := 20.0 * (1.0 - errRatio/0.25)
			return clampScore(int16(math.Round(raw)))
		}
	}

	return -1
}

func ratioToScore(ratio float64) int16 {
	if ratio < 0 {
		ratio = 0
	}
	if ratio > 1 {
		ratio = 1
	}
	return clampScore(int16(math.Round(ratio * 20.0)))
}

func clampScore(s int16) int16 {
	if s < 0 {
		return 0
	}
	if s > 20 {
		return 20
	}
	return s
}

func absInt16(v int16) int16 {
	if v < 0 {
		return -v
	}
	return v
}

func asFloat(v any) (float64, bool) {
	switch n := v.(type) {
	case float64:
		return n, true
	case int:
		return float64(n), true
	case int64:
		return float64(n), true
	default:
		return 0, false
	}
}
