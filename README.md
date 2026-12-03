# Neptune

**Your information. Within reach.**

Neptune is a native iOS and watchOS app: import documents on iPhone, prepare them for the
Apple Watch, and read them on your wrist — offline, private, no account and no backend.

> Status: in active development. See [PROGRESS.md](PROGRESS.md) and [TASKS.md](TASKS.md).
> Build and install instructions will be completed here as the Xcode project lands.

## Repository layout (planned)

| Path | Contents |
|---|---|
| `Neptune.xcodeproj` | Xcode project with shared schemes |
| `Shared/` | Code shared by iOS and watchOS (models, transfer protocol, design tokens) |
| `iOS/` | iPhone app |
| `watchOS/` | Apple Watch app |
| `Tests/` | Unit tests |
| `docs/` | Architecture, design system, testing |

## Collaborators

The repository is private. To invite a collaborator:

```bash
gh repo edit --visibility private   # stays private
gh api -X PUT repos/<owner>/Neptune/collaborators/<their-github-username> -f permission=push
```

Or: GitHub → the repository → Settings → Collaborators → Add people.
