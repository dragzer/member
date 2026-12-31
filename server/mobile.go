package member

import "dragz-admin/server/internal/validation"

// normalizeMobile canonicalizes a member mobile through the shared platform
// rule before it is written or looked up, so the global unique index on
// member_user.mobile cannot be bypassed by formatting differences. Mainland
// numbers stay in their historical bare 11-digit form; international numbers
// are normalized to E.164.
func normalizeMobile(raw string) (string, error) {
	canonical, err := validation.NormalizeMobile(raw)
	if err != nil {
		return "", ErrMobileInvalid
	}
	return canonical, nil
}
