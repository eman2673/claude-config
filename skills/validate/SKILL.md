---
name: validate
description: >
  Runs the full validation suite: TypeScript type checking, ESLint, Prettier, and unit tests.
  Reports results in a structured format. Use to verify code quality at any point.
user-invocable: true
argument-hint: '[core|quill|all]'
---

# Validate

Run the full quality gate for: **$ARGUMENTS** (default: all)

## Execution

Run these checks in order. Stop early if types fail (downstream checks become noisy).

### 1. TypeScript

```bash
pnpm -r exec tsc --noEmit
```

### 2. Lint

```bash
# All
pnpm lint
# Or scoped
pnpm -F $ARGUMENTS lint
```

### 3. Format Check

```bash
pnpm format --check
```

### 4. Unit Tests

```bash
# All
pnpm test
# Or scoped
pnpm -F $ARGUMENTS test
```

## Output

Report results as:

```
## Validation Results

| Check      | Status | Details          |
|------------|--------|------------------|
| TypeScript | ✓/✗    | N errors         |
| ESLint     | ✓/✗    | N errors, M warnings |
| Prettier   | ✓/✗    | N files need formatting |
| Tests      | ✓/✗    | N passed, M failed |
```

If any check fails, list the specific errors grouped by file.

If all checks pass, respond with a single line: **All validations passed.**
