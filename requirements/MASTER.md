# PAM mission | Spit a Brainrot!

Build and test an original eight-player Roblox simulator in Luau for desktop, mobile, tablet and console. Implement actual files. A longer spit offers better creatures and a faster pursuing wall. Auto-grab at impact. Run home to keep the creature. Display it for passive income and upgrade power and speed independently.

## Every session

1. Read ../state/CURRENT.md and ../state/TASKS.md relative to this file. Check the working tree against the handoff.
2. Open only the active task file below. Load a named reference when needed and inspect only relevant code or test excerpts. Never concatenate this directory or read all past logs.
3. Pick one small verifiable change. Implement, test, fix and retest. Server owns money, run outcomes, rewards, movement validation and inventory. Validate inputs and rate-limit requests. Preserve existing work.
4. Record evidence in ../state/TESTS.md and update the task row. Overwrite CURRENT.md with a short handoff including exact next action. Keep it under 200 words. Keep long logs out of the handoff.
5. Continue in order while context allows. Before a reset or when context gets tight, checkpoint and resume from here in a fresh session. Never assume a new session remembers chat. Mark blocked checks pending and continue independent work. Never claim unrun tests passed.

Treat requirements as stable. Log reversible design decisions in ../state/DECISIONS.md. Owner corrections take priority. No publishing, purchases or irreversible external actions without approval. If Studio is unavailable, build compatible source and document pending runtime checks.

## Task index

- 01-Foundation.md
- 02-Launch.md
- 03-Chase.md
- 04-Banking.md
- 05-Economy.md
- 06-World.md
- 07-Interface.md
- 08-Progression.md
- 09-Social.md
- 10-Events.md
- 11-Store.md
- 12-Polish.md
- 13-Release.md



Reference files are beside this file. ideas.md is optional only.

# MANDATORY DEVELOPMENT ENVIRONMENT

Primary Game Engine: Roblox Studio
Programming Language: Luau
Target Platform: Roblox

PAM must:

- Use Roblox Studio to build and test the game.
- Use available Roblox Studio MCP tools or plugins
  to directly interact with Roblox Studio.
- Create actual game objects, environments, models,
  scripts, animations and interfaces.
- Use Rojo for filesystem synchronization where available.
- Use Blender for custom 3D assets when appropriate.
- Perform Play Mode testing after each development phase.
- Perform multiplayer testing using Studio's server
  and client simulation.
- Inspect the Roblox Studio Output window for errors.
- Correct errors before marking a phase complete.
- Save the finished game as a .rbxl or .rbxlx file.
- Never publish the game without Brian's approval.

The objective is a fully playable Roblox Studio game,
not simply a collection of Luau scripts.

If Roblox Studio connectivity is unavailable, continue
independent development and record pending Studio tests.
