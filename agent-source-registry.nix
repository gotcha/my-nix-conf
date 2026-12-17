# Shared registry for optional, owner-reviewed source checkouts. All paths are
# relative to agentSources.root. The account wrapper and Home Manager consume
# this same registry so validation cannot silently omit registered files.
{
  skillRoots = {
    "skills" = [
      "add-skill"
      "grilling"
      "sats-dev-init"
    ];
    "poteto-mode-port/skills" = [
      "architect"
      "arena"
      "automate-me"
      "benchmark-checklist"
      "blast-radius"
      "bro"
      "correct"
      "create-verification-skill"
      "dr-eggbot"
      "figure-it-out"
      "gt-leader"
      "how"
      "in-your-own-words"
      "interrogate"
      "ketchup"
      "maintain-verification-skill"
      "make-bot-ui"
      "no-comments"
      "poteto-help"
      "poteto-mode"
      "principle-attack-the-premise"
      "principle-boundary-discipline"
      "principle-build-the-lever"
      "principle-encode-lessons-in-structure"
      "principle-explain-the-number"
      "principle-exhaust-the-design-space"
      "principle-experience-first"
      "principle-fix-root-causes"
      "principle-foundational-thinking"
      "principle-guard-the-context-window"
      "principle-laziness-protocol"
      "principle-make-operations-idempotent"
      "principle-migrate-callers-then-delete-legacy-apis"
      "principle-minimize-reader-load"
      "principle-model-the-domain"
      "principle-never-block-on-the-human"
      "principle-outcome-oriented-execution"
      "principle-prove-it-works"
      "principle-redesign-from-first-principles"
      "principle-separate-before-serializing-shared-state"
      "principle-sequence-verifiable-units"
      "principle-subtract-before-you-add"
      "principle-test-behavior-not-implementation"
      "principle-type-system-discipline"
      "recall"
      "reflect"
      "setup-pstack"
      "show-me-your-work"
      "swarm"
      "tdd"
      "teach"
      "technical-writing"
      "typescript-best-practices"
      "unslop"
      "why"
    ];
  };

  checkoutLinks = {
    ".config/goose/pstack-models.md" = "poteto-mode-port/hints/pstack-models.md";
  };

  # Goose rejects final-component symlinks for these definitions, so its
  # recipe and agent files are installed as regular files by the safe helper.
  recipeFiles = [
    "poteto-mode-port/recipes/poteto-mode.yaml"
    "poteto-mode-port/recipes/dr-eggbot.yaml"
    "poteto-mode-port/agents/poteto-agent.yaml"
    "poteto-mode-port/agents/comment-sicko.yaml"
    "poteto-mode-port/agents/gt-sleuth.yaml"
    "poteto-mode-port/agents/gt-scribe.yaml"
    "poteto-mode-port/agents/gt-architect.yaml"
    "poteto-mode-port/agents/gt-proto.yaml"
    "poteto-mode-port/agents/gt-planner.yaml"
    "poteto-mode-port/agents/gt-builder.yaml"
  ];
}
