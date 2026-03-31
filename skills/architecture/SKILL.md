---
name: architecture
description: >
  Boom monorepo architecture map — controllers, services, DI container, database schema,
  quill screens and components, shared packages, and key patterns. Preloaded into agents
  that need codebase orientation without reading files from scratch.
user-invocable: false
---

# Boom Architecture Map

## apps/core — Backend API

### Controllers (`apps/core/src/controllers/`)

| Controller                 | Route prefix                     | Responsibility                           |
| -------------------------- | -------------------------------- | ---------------------------------------- |
| `ArtifactsController`      | `quill/notes/{noteId}/artifacts` | AI-generated artifacts attached to notes |
| `CalendarController`       | `calendar`                       | Calendar integrations and availability   |
| `ClientController`         | `clients`                        | Client/organization management           |
| `DonorActionController`    | `donor-actions`                  | Donor action tracking                    |
| `DonorController`          | `donors`                         | Donor profiles and data                  |
| `EmailController`          | `email`                          | Email campaign and notification dispatch |
| `FeedbackController`       | `quill/feedback`                 | Quill feedback collection                |
| `HealthController`         | `health`                         | Service health checks                    |
| `IngestionController`      | `ingestion`                      | CSV and third-party data ingestion       |
| `IntegrationController`    | `integrations`                   | OAuth credential management              |
| `NotesController`          | `quill/notes`                    | Note CRUD and transcription              |
| `PrioritizationController` | `prioritization`                 | Donor prioritization scoring             |
| `QuillController`          | `quill`                          | Quill user and session management        |
| `UserController`           | `users`                          | User profiles and preferences            |

### Services (`apps/core/src/services/`)

| Group          | Services                                                                                                                                             |
| -------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| Domain         | `ClientService`, `DonorService`, `UserService`, `QuillUserService`, `NoteService`, `ArtifactService`, `FeedbackService`, `RecordingService`          |
| AI/ML          | `LLMService`, `AWSBedrockService`, `OpenAIService`, `InsightsService`, `ArtifactGenerationService`                                                   |
| Transcription  | `TranscriptionService`, `AssemblyAIService`, `AwsTranscribeService`, `DeepgramService`                                                               |
| Integrations   | `IntegrationService`, `OAuthCredentialsService`, `SalesforceService`, `BlackbaudService`, `GoogleCalendarService`, `GmailService`, `FreewillService` |
| Ingestion      | `IngestionService`, `CSVIngestionService`, `CSVValidationService`, `MappingDerivationService`                                                        |
| Notifications  | `EmailNotificationService`, `DigestNotificationService`, `EmailService`                                                                              |
| Infrastructure | `DatabaseService`, `ConfigService`, `LoggerService`, `CookieService`, `S3Service`, `EventBridgeService`, `LambdaInvokerService`                      |

### DI Container (`apps/core/src/container/`)

- `global.container.ts` — singleton Inversify parent container
- `app.container.ts` — child container, includes `App.initApp()` bootstrap
- `decorators.ts` — `@Injectable()` (auto-registers, supports Singleton/Transient scope), `@InjectableChild()` (for ORM models)
- `module.ts` — loads config, logging, and all bindings via `bootstrap()`
- `tsoa-ioc.ts` — container factory for TSOA route handlers

**DI pattern:**

```ts
@Injectable()
class MyService {
  constructor(@inject(DependencyService) dep: DependencyService) {}
}
// Singleton by default. Transient: @Injectable({ scope: 'Transient' })
```

### TSOA Pattern

- Config: `apps/core/tsoa.json` — scans `src/**/*.controller.ts`, generates `src/.generated/routes.ts`
- Decorators: `@Route()`, `@Get()`, `@Post()`, `@Put()`, `@Patch()`, `@Delete()`, `@Body()`, `@Path()`, `@Query()`, `@Security()`, `@Tags()` from `@tsoa/runtime`
- Auth: `src/middleware/auth.middleware.ts` — `expressAuthentication()` (JWT)
- After adding/changing a controller, routes regenerate on `pnpm -F core dev` or `pnpm -F core build`

**Controller pattern:**

```ts
@Injectable()
@Route('resource')
export class MyController extends Controller {
  constructor(@inject(MyService) private svc: MyService) {}
  @Get() async list(): Promise<MyType[]> {
    return this.svc.list();
  }
}
```

### ORM Models (`apps/core/src/models/`)

- Sequelize-typescript with `@Table`, `@Column`, `@BelongsTo`, `@HasOne`, `@HasMany`
- Each model uses `@InjectableChild` for DI registration
- Models: `ClientORM`, `DonorProfileORM`, `DonorPrioritizedORM`, `DonorHistoryORM`, `UserORM`, `NoteORM`, `TranscriptORM`, `InsightORM`, `ArtifactORM`, `RecordingORM`, `FeedbackORM`, `OAuthCredentialsORM`

---

## apps/quill — Frontend (Expo Web / React Native)

### Screen Structure (`apps/quill/src/app/` — file-based Expo Router)

- `index.tsx` — app shell with auth guard
- `login.tsx` — authentication entry
- `verify.tsx` — magic link verification
- `terms.tsx` — terms acceptance
- `integrations.tsx` — OAuth integration UI
- `notes/index.tsx` — notes list
- `notes/new.tsx` — create note
- `notes/[noteId]/index.tsx` — note detail (editor, transcript, insights tabs)
- `notes/[noteId]/components/` — `EditInsightsModal`, `GenerativeActionsMenu`, `TranscriptDrawer`, `ArtifactListDrawer`, `LeaveWithoutSavingModal`
- `notes/components/` — `LocationModal`, `EmailArtifactEditor`, `DeleteNoteModal`, `AddEditAttendeesModal`, `MultiInputModal`

### Components (`apps/quill/src/components/`)

| Directory                        | Contents                                                                                 |
| -------------------------------- | ---------------------------------------------------------------------------------------- |
| `Modal/`                         | `Modal.tsx` (Paper Dialog/Portal), `DrawerModal.tsx` (RN Modal slide), `ModalButton.tsx` |
| `Button/`                        | Primary button variants                                                                  |
| `ActionBar/`, `ActionContainer/` | Bottom action toolbars                                                                   |
| `TabBar/`                        | Navigation tab bar                                                                       |
| `RichText/`                      | Rich text editor components                                                              |
| `Feedback/`                      | Multi-step feedback form including `FeedbackWriteInModal`                                |
| `PropertyChip/`                  | Tag/badge display                                                                        |
| `Menu/`                          | Dropdown menus                                                                           |
| `AvatarButtonMenu/`              | User avatar with dropdown                                                                |
| `layouts/PageLayout`             | Page scaffold                                                                            |

**Modal rendering tracks:**

- Track A (Paper Portal/Dialog): `Modal.tsx`, `MultiInputModal`, `LocationModal` — handles stacking via Paper
- Track B (RN `Modal` transparent): `DrawerModal`, `FeedbackWriteInModal`, `LeaveWithoutSavingModal` — used when Paper Portal stacking is insufficient

### API Client (`apps/quill/src/queryHooks/`)

- Import from `@boom/tsoa-client`: `apiOf()` factory + API class references
- Query hooks use TanStack Query: `useNotes()`, `useArtifacts()`, `useFeedback()`, etc.

```ts
import { apiOf, QuillApi } from '@boom/tsoa-client';
const api = apiOf(QuillApi);
const result = await api.createNote(data);
```

If API contracts change, rebuild: `pnpm -F tsoa-client build`

### Providers (`apps/quill/src/providers/`)

- `AuthProvider` — session state and JWT token management
- `NavigationSourceContext` — navigation origin tracking
- Theme providers in `src/theme/` (tokens in `src/theme/tokens.ts`)

---

## packages/common — Shared Types & Utilities

- `src/types/api-model/` — `artifact.ts`, `quill.ts`, `user.ts`, `feedback.ts`, `integration.ts`, `donor-action.ts`, `user-preferences.ts`, `client.ts`
- `src/types/enums/` — `artifact-type.ts`, `note-status.ts`, `insight-type.ts`, `feedback.ts`, `connection-status.ts`
- `src/utils/` — `getDisplayName()`, `object.ts` (deep clone, object utils)
- Barrel: `src/types/index.ts` exports `API` and `Enums` namespaces

```ts
import type { API } from '@boom/common/types';
import { Enums } from '@boom/common/types';
```

**Rule**: only pure logic here — no Node-only or browser-only APIs. Types and isomorphic utils only.

---

## packages/gherkish — BDD Test DSL

Custom Vitest-based BDD framework. Lives in the monorepo — it can be modified.

- `src/utils/http.client.ts` — HTTP request builder and assertions
- `src/utils/db/` — PostgreSQL client (`pg.client.ts`, `db.client.ts`)
- `src/utils/fakish/` — data factory/faker utilities
- `src/utils/wiremock/` — mock server integration
- `src/step-types.ts` — type-safe `Given`, `When`, `Then` builders
- `src/feature.ts`, `src/scenario.ts` — test grouping and lifecycle

Globals loaded via `useUtils()` in `apps/core-e2e/src/support/setup.ts`:

```ts
(DB.query(), HTTP.get(), WireMock.stub());
```

Shared steps and fixtures: `apps/core-e2e/src/support/`

---

## Database Schema (`apps/core/db/migrations/`)

| Table                   | Purpose                                                          |
| ----------------------- | ---------------------------------------------------------------- |
| `clients`               | Organizations using the platform                                 |
| `users`                 | User accounts (email, name, job title, terms acceptance)         |
| `quill_users`           | Quill-specific user records                                      |
| `magic_links`           | Passwordless login tokens                                        |
| `notes`                 | Call/meeting notes with state (IN_PROGRESS / PENDING / COMPLETE) |
| `recordings`            | Audio file metadata (S3 path, deletion markers)                  |
| `transcripts`           | Speech-to-text outputs (provider, utterances JSONB)              |
| `insights`              | AI-extracted insights (type, contents JSONB)                     |
| `artifacts`             | Generated emails/summaries (type, title, content)                |
| `feedback`              | User feedback on AI outputs                                      |
| `donor_profiles`        | Donor records with demographics and external IDs                 |
| `donor_prioritized`     | Priority scores, next actions, email drafts                      |
| `donor_actions`         | History of actions taken on donors                               |
| `donor_history`         | Audit log of donor attribute changes                             |
| `donor_history_summary` | Materialized view of donor changes                               |
| `ingestion_sources`     | Third-party data source connections                              |
| `oauth_credentials`     | Integration OAuth tokens                                         |
| `user_preferences`      | User settings (notifications, display)                           |
| `notifications`         | Email/digest delivery log                                        |
| `async_tasks`           | Background job queue                                             |
| `insights_jobs`         | AI insight generation job tracking                               |

**Migration naming**: `V{YYYYMMDDHHMMSS}__{description}.sql`
**Generate new migration**: `db generate migration`

---

## Key File Paths

| What                    | Where                                         |
| ----------------------- | --------------------------------------------- |
| Controllers             | `apps/core/src/controllers/`                  |
| Services                | `apps/core/src/services/`                     |
| ORM models              | `apps/core/src/models/`                       |
| DI container            | `apps/core/src/container/`                    |
| Generated routes        | `apps/core/src/.generated/routes.ts`          |
| Migrations              | `apps/core/db/migrations/schemas/`            |
| Common types            | `packages/common/src/types/`                  |
| TSOA client (generated) | `packages/tsoa-client/src/.generated/client/` |
| Quill screens           | `apps/quill/src/app/`                         |
| Quill components        | `apps/quill/src/components/`                  |
| Quill query hooks       | `apps/quill/src/queryHooks/`                  |
| Theme tokens            | `apps/quill/src/theme/tokens.ts`              |
| Gherkish                | `packages/gherkish/src/`                      |
| E2E support             | `apps/core-e2e/src/support/`                  |
| E2E tests               | `apps/core-e2e/src/`                          |
