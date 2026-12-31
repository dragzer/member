package member

import (
	"regexp"
	"strings"

	"github.com/nyaruka/phonenumbers"
)

// defaultMobileRegion is used to parse numbers entered without a country
// code, such as a bare 11-digit mainland China mobile number. International
// numbers must carry a leading "+" (or the 00 international prefix).
const defaultMobileRegion = "CN"

// mainlandMobilePattern pins mainland China numbers independently of the
// bundled libphonenumber metadata, so a metadata refresh cannot silently
// loosen the 11-digit 1[3-9] rule.
var mainlandMobilePattern = regexp.MustCompile(`^1[3-9]\d{9}$`)

// normalizeMobile canonicalizes a member mobile with the shared platform rule
// before it is written or looked up, so the global unique index on
// member_user.mobile cannot be bypassed by formatting differences. The rule
// is vendored here because plugin servers may only import the host packages
// listed in the engine contract (internal/validation is not one of them).
// An empty input is allowed (the field is optional) and returns ("", nil).
// Mainland China numbers are normalized to the bare 11-digit form to stay
// compatible with historical rows and the unique index; all other valid
// international numbers are returned in E.164 form (e.g. "+14155552671").
// Spacing, hyphens, parentheses, dots and the 00/86 country prefix are
// accepted.
func normalizeMobile(raw string) (string, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return "", nil
	}
	// phonenumbers.Parse silently discards alphabetic characters, so reject
	// them before parsing to keep the rule strict for form input.
	for index, r := range trimmed {
		switch {
		case r >= '0' && r <= '9', r == ' ', r == '-', r == '(', r == ')', r == '.':
		case r == '+' && index == 0:
		default:
			return "", ErrMobileInvalid
		}
	}
	number, err := phonenumbers.Parse(trimmed, defaultMobileRegion)
	if err != nil || !phonenumbers.IsValidNumber(number) {
		return "", ErrMobileInvalid
	}
	e164 := phonenumbers.Format(number, phonenumbers.E164)
	if number.GetCountryCode() == 86 {
		national := strings.TrimPrefix(e164, "+86")
		if !mainlandMobilePattern.MatchString(national) {
			return "", ErrMobileInvalid
		}
		return national, nil
	}
	return e164, nil
}
