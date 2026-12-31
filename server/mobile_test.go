package member

import (
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestNormalizeMobile(t *testing.T) {
	cases := []struct {
		in   string
		want string
	}{
		{"13800001111", "13800001111"},
		{"+86 138-0000-1111", "13800001111"},
		{"008613800001111", "13800001111"},
		{"+1 (415) 555-2671", "+14155552671"},
		{"+442079460958", "+442079460958"},
		{"", ""},
	}
	for _, tc := range cases {
		got, err := normalizeMobile(tc.in)
		if err != nil {
			t.Errorf("normalizeMobile(%q) unexpected error: %v", tc.in, err)
			continue
		}
		if got != tc.want {
			t.Errorf("normalizeMobile(%q) = %q, want %q", tc.in, got, tc.want)
		}
	}
	for _, in := range []string{"12800001111", "1380000111", "12345", "+8612800001111", "+1234567"} {
		if got, err := normalizeMobile(in); !errors.Is(err, ErrMobileInvalid) {
			t.Errorf("normalizeMobile(%q) = (%q, %v), want ErrMobileInvalid", in, got, err)
		}
	}
}

func TestNormalizeAccountRequestMobileRule(t *testing.T) {
	req := saveAccountRequest{Mobile: "+86 138-0000-1111"}
	if err := normalizeAccountRequest(&req, true); err != nil {
		t.Fatalf("formatted mainland mobile should normalize and pass: %v", err)
	}
	if req.Mobile != "13800001111" {
		t.Fatalf("normalizeAccountRequest mobile = %q, want 13800001111", req.Mobile)
	}

	req = saveAccountRequest{Mobile: "+1 (415) 555-2671"}
	if err := normalizeAccountRequest(&req, true); err != nil {
		t.Fatalf("international mobile should pass: %v", err)
	}
	if req.Mobile != "+14155552671" {
		t.Fatalf("normalizeAccountRequest mobile = %q, want +14155552671", req.Mobile)
	}

	req = saveAccountRequest{Mobile: "12345"}
	if err := normalizeAccountRequest(&req, true); !errors.Is(err, ErrMobileInvalid) {
		t.Fatalf("short mobile on create = %v, want ErrMobileInvalid", err)
	}

	req = saveAccountRequest{Mobile: "12800001111"}
	if err := normalizeAccountRequest(&req, false); !errors.Is(err, ErrMobileInvalid) {
		t.Fatalf("invalid prefix on update = %v, want ErrMobileInvalid", err)
	}

	req = saveAccountRequest{Mobile: "+8612800001111"}
	if err := normalizeAccountRequest(&req, false); !errors.Is(err, ErrMobileInvalid) {
		t.Fatalf("invalid mainland mobile on update = %v, want ErrMobileInvalid", err)
	}

	req = saveAccountRequest{Mobile: ""}
	if err := normalizeAccountRequest(&req, true); !errors.Is(err, ErrFieldsInvalid) {
		t.Fatalf("empty mobile on create = %v, want ErrFieldsInvalid", err)
	}
	if err := normalizeAccountRequest(&req, false); err != nil {
		t.Fatalf("empty mobile on legacy update should stay allowed: %v", err)
	}
}

func TestMemberMobileInvalidResponse(t *testing.T) {
	cases := []struct {
		name  string
		write func(http.ResponseWriter, *http.Request)
	}{
		{"service error", func(w http.ResponseWriter, r *http.Request) { writeMemberError(w, r, ErrMobileInvalid) }},
		{"handler error", badMemberMobile},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			rec := httptest.NewRecorder()
			tc.write(rec, httptest.NewRequest(http.MethodPost, "/api/member/accounts", nil))
			if rec.Code != http.StatusBadRequest {
				t.Fatalf("status = %d, want 400", rec.Code)
			}
			var body struct {
				Code    int    `json:"code"`
				Message string `json:"message"`
			}
			if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
				t.Fatalf("decode response: %v", err)
			}
			if body.Code != 40001 || body.Message != "errors.mobile_invalid" {
				t.Fatalf("response = %+v, want code 40001 and errors.mobile_invalid", body)
			}
		})
	}
}

func TestMemberKeyword(t *testing.T) {
	pattern, id := memberKeyword("  ")
	if pattern.Valid || id.Valid {
		t.Fatalf("empty keyword should yield null params, got %+v %+v", pattern, id)
	}

	pattern, id = memberKeyword("alice")
	if !pattern.Valid || pattern.String != "%alice%" || id.Valid {
		t.Fatalf("text keyword: got %+v %+v", pattern, id)
	}

	pattern, id = memberKeyword("2")
	if !pattern.Valid || pattern.String != "%2%" || !id.Valid || id.Int64 != 2 {
		t.Fatalf("numeric keyword: got %+v %+v", pattern, id)
	}

	// The UI renders member numbers zero-padded to 12 digits; searching that
	// displayed form must resolve to the raw primary key.
	pattern, id = memberKeyword("000000000002")
	if !id.Valid || id.Int64 != 2 {
		t.Fatalf("zero-padded member number: got %+v %+v", pattern, id)
	}

	pattern, id = memberKeyword("99999999999999999999999")
	if !pattern.Valid || id.Valid {
		t.Fatalf("overflowing digits should only produce a LIKE pattern: got %+v %+v", pattern, id)
	}
}
