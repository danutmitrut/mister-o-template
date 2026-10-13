# mister-o-template

Un agent Claude Code personal, 24/7, care rulează pe Mac și comunică prin Telegram.

> **Vrei să-l folosești pe Windows sau fără rulare permanentă?** Varianta [nova-asistent-telegram](https://github.com/NovaCortex-Agentic-System/nova-asistent-telegram) merge pe Mac și Windows, folosește pluginul Telegram oficial al Claude Code (Channels) și se instalează mai simplu. Diferența: trăiește cât e terminalul deschis, nu 24/7.

Bazat pe [OpenClawdCode](https://skool.com/openclawdcode) (Lesson 3), extins cu supervisor de uptime, memory consolidation (dream), multimodal knowledge base și feedback loop automat.

---

## Ce face acest agent

- Primește și răspunde la mesaje Telegram
- Rulează task-uri periodice (heartbeat la 30 de minute)
- Rămâne activ permanent via launchd + tmux + caffeinate
- Se repornește automat după 71 ore pentru context fresh
- Consolidează memoria zilnic (skill-ul dream)
- Monitorizează propria stare (supervisor cu alerte Telegram)

---

## Prerequisite

- macOS (launchd este macOS-only)
- [Claude Code CLI](https://claude.ai/code) instalat și autentificat
- `tmux` instalat: `brew install tmux`
- Un bot Telegram creat via [@BotFather](https://t.me/botfather)
- ID-ul tău Telegram numeric (vezi instrucțiunile din `.env.example`)

---

## Instalare

### 1. Clonează repo-ul

```bash
git clone https://github.com/danutmitrut/mister-o-template
cd mister-o-template
```

### 2. Configurează `.env`

```bash
cp .env.example .env
```

Editează `.env` și completează:
- `TELEGRAM_BOT_TOKEN` — tokenul de la @BotFather
- `TELEGRAM_ALLOWED_USER` — ID-ul tău numeric Telegram

### 3. Completează fișierele de identitate

Editează fiecare fișier stub și înlocuiește placeholder-urile cu datele tale:

| Fișier | Ce completezi |
|--------|--------------|
| `IDENTITY.md` | Numele și personalitatea agentului |
| `SOUL.md` | Regulile de comportament |
| `USER.md` | Informații despre tine |
| `CONTRACT.md` | Granița de delegare |
| `TOOLS.md` | Toolurile disponibile |

`MEMORY.md`, `DECISIONS.md`, `GROUND-TRUTH.md` pot rămâne goale la start — agentul le populează singur.

### 4. Pornește Claude Code și rulează onboarding

```bash
claude
```

În Claude Code, rulează:
```
/onboarding
```

Skill-ul de onboarding detectează ce ai deja configurat și te ghidează prin pașii rămași, inclusiv configurarea launchd pentru persistență permanentă.

### 5. Verifică că agentul rulează

```bash
tmux ls
```

Expected: `my-agent: 1 windows ...`

Trimite un mesaj botului tău pe Telegram. Ar trebui să primești răspuns în cel mult 1 minut.

---

## Structura repo-ului

```
mister-o-template/
├── CLAUDE.md          # Instrucțiuni pentru agent (citit la fiecare sesiune)
├── IDENTITY.md        # Cine ești tu (agentul) — completează
├── SOUL.md            # Cum te comporți — completează
├── USER.md            # Despre utilizator — completează
├── CONTRACT.md        # Granița de delegare — completează
├── TOOLS.md           # Tooluri disponibile — completează
├── MEMORY.md          # Memorie pe termen lung — agentul completează
├── DECISIONS.md       # Decizii permanente — agentul completează
├── GROUND-TRUTH.md    # Starea sistemelor — agentul completează
├── HEARTBEAT.md       # Checklist heartbeat — personalizează
├── config.json        # Configurație cron-uri și supervisor
├── .env.example       # Template pentru variabile de mediu
├── scripts/           # Scripturi de infrastructură
├── tests/             # Suite de teste bash
└── .claude/
    └── skills/        # Skills pentru agent
        ├── onboarding/      # Wizard de setup
        ├── telegram-bot/    # Integrare Telegram
        ├── dream/           # Consolidare memorie
        ├── skill-optimizer/ # Audit rulare skills
        └── multimodal-rag/  # Knowledge base local
```

---

## Adăugarea de skills personalizate

Creează un director în `.claude/skills/` cu un fișier `SKILL.md`:

```
.claude/skills/
└── my-skill/
    └── SKILL.md    # Instrucțiunile skill-ului
```

Invocă din Claude Code cu `/my-skill`.

---

## Comenzi utile

```bash
# Atașare la sesiunea live a agentului
tmux attach -t my-agent

# Detașare fără să oprești (Ctrl+B, apoi D)

# Verificare stare
tmux ls

# Restart manual
launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.my-agent.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.my-agent.plist

# Vizualizare loguri
cat ~/.agent-logs/activity.log
cat ~/.agent-logs/crashes.log
```

---

## Credits

Infrastructura de bază: [OpenClawdCode](https://skool.com/openclawdcode) de grandamenium.
Extensii: supervisor uptime, dream memory consolidation, multimodal-rag, feedback loop.
