# TODO Items

## Cryptography Deprecation Warnings

**Priority**: Medium  
**Effort**: Low (search and replace)

The cryptography library has deprecated naive datetime properties in favor of UTC versions.

**Affected files** (at least):
- `certificate_engine/tests/test_crl.py:95` - `revocation_date` → `revocation_date_utc`

**Full list of deprecated properties to update**:
- `revocation_date` → `revocation_date_utc`
- `not_valid_before` → `not_valid_before_utc`  
- `not_valid_after` → `not_valid_after_utc`

**How to fix**:
```bash
# Find all instances
grep -r "revocation_date" --include="*.py" certificate_engine/
grep -r "not_valid_before" --include="*.py" certificate_engine/
grep -r "not_valid_after" --include="*.py" certificate_engine/

# Replace with UTC versions (after reviewing each)
```

**References**:
- Cryptography changelog: https://cryptography.io/en/latest/changelog/
- Related to cryptography 44.0.0 compatibility work already done

**Impact**: Tests work now but will break in future cryptography versions when deprecated properties are removed.
