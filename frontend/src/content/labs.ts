import YAML from 'yaml';

export interface LabTask {
  id: string;
  title: string;
  instructions: string;
  hints: string[];
  validation?: {
    command: string;
    expectedOutput?: string;
  };
}

export interface Lab {
  id: string;
  title: string;
  description: string;
  estimatedMinutes: number;
  tasks: LabTask[];
  useRealValidation?: boolean; // If true, validation runs via SSH; if false, mock validation
}

// Lab pack metadata (optional, for external lab packs)
export interface LabPack {
  name?: string;
  version?: string;
  description?: string;
  labs: Lab[];
}

/**
 * Default labs used when no external lab pack is configured.
 * These are simple getting-started labs that work without SSH validation.
 */
export const defaultLabs: Lab[] = [
  {
    id: 'getting-started',
    title: 'Getting Started',
    description: 'Welcome to the lab environment! Learn how to navigate and use the interface.',
    estimatedMinutes: 5,
    useRealValidation: false,
    tasks: [
      {
        id: 'welcome',
        title: 'Welcome to the Lab',
        instructions: `
## Welcome to Your Lab Environment

This is your hands-on training environment. On the right side, you have a terminal connected to a Linux system.

### How to Use This Interface

1. **Terminal** (right panel): Type commands here
2. **Instructions** (left panel): Read the task instructions
3. **Validate Button**: Click to check your work
4. **Task Navigation**: Use the dots at the top to switch between tasks

### Try It Out

In the terminal, type a simple command:

\`\`\`bash
echo "Hello, Lab!"
\`\`\`

When ready, click **Validate** to continue.
        `,
        hints: [
          'Click in the terminal area to focus it',
          'Type commands and press Enter to execute',
        ],
        validation: {
          command: 'echo "Welcome complete"',
          expectedOutput: 'Welcome complete',
        },
      },
      {
        id: 'basic-navigation',
        title: 'Basic Navigation',
        instructions: `
## Basic Terminal Navigation

Let's learn some essential commands for navigating the filesystem.

### Key Commands

| Command | Description |
|---------|-------------|
| \`pwd\` | Print working directory |
| \`ls\` | List files and directories |
| \`cd\` | Change directory |

### Try These Commands

1. See where you are:
\`\`\`bash
pwd
\`\`\`

2. List files in the current directory:
\`\`\`bash
ls -la
\`\`\`

3. Change to the home directory:
\`\`\`bash
cd ~
\`\`\`

Click **Validate** when you're done exploring.
        `,
        hints: [
          'Use `cd ~` to always return to your home directory',
          'The `ls -la` flag shows hidden files and details',
        ],
        validation: {
          command: 'echo "Navigation complete"',
          expectedOutput: 'Navigation complete',
        },
      },
    ],
  },
  {
    id: 'environment-check',
    title: 'Environment Check',
    description: 'Verify your lab environment is configured correctly.',
    estimatedMinutes: 3,
    useRealValidation: false,
    tasks: [
      {
        id: 'check-system',
        title: 'System Information',
        instructions: `
## Check Your Environment

Let's verify the lab environment is working correctly.

### Commands to Try

1. Check the operating system:
\`\`\`bash
uname -a
\`\`\`

2. Check available memory:
\`\`\`bash
free -h
\`\`\`

3. Check disk space:
\`\`\`bash
df -h
\`\`\`

### What You Should See

- A Linux-based system
- Available memory and disk space
- The terminal responding to your commands

Click **Validate** to complete this lab.
        `,
        hints: [
          'If commands are not found, the environment may not be fully configured',
          'Contact your instructor if you see errors',
        ],
        validation: {
          command: 'echo "Environment OK"',
          expectedOutput: 'Environment OK',
        },
      },
    ],
  },
];

/**
 * Mutable labs array for backward compatibility.
 * Initially set to defaultLabs, updated by loadLabs().
 */
export let labs: Lab[] = [...defaultLabs];

/**
 * Load labs from an external URL or return default labs.
 * 
 * Checks VITE_LABS_URL environment variable:
 * - If set, fetches and parses YAML/JSON from that URL
 * - If not set or fetch fails, returns defaultLabs
 * 
 * Supports both YAML (.yaml, .yml) and JSON formats.
 * The content can be either:
 * - A LabPack object with { labs: Lab[] } structure
 * - A plain Lab[] array
 * 
 * @returns Promise<Lab[]> The loaded labs
 */
export async function loadLabs(): Promise<Lab[]> {
  const labsUrl = import.meta.env.VITE_LABS_URL;
  
  if (!labsUrl) {
    console.log('[Labs] No VITE_LABS_URL configured, using default labs');
    labs = [...defaultLabs];
    return labs;
  }

  console.log(`[Labs] Loading labs from: ${labsUrl}`);
  
  try {
    const response = await fetch(labsUrl);
    
    if (!response.ok) {
      throw new Error(`HTTP ${response.status}: ${response.statusText}`);
    }
    
    const text = await response.text();
    
    // Parse as YAML (also handles JSON since JSON is valid YAML)
    const data = YAML.parse(text);
    
    // Support both LabPack format and plain array
    let loadedLabs: Lab[];
    if (Array.isArray(data)) {
      loadedLabs = data;
    } else if (data.labs && Array.isArray(data.labs)) {
      // LabPack format
      if (data.name) {
        console.log(`[Labs] Loaded lab pack: ${data.name}${data.version ? ` v${data.version}` : ''}`);
      }
      loadedLabs = data.labs;
    } else {
      throw new Error('Invalid lab pack format: expected array or { labs: [...] }');
    }
    
    if (loadedLabs.length === 0) {
      console.warn('[Labs] Lab pack is empty, using default labs');
      labs = [...defaultLabs];
      return labs;
    }
    
    // Basic validation
    for (const lab of loadedLabs) {
      if (!lab.id || !lab.title || !Array.isArray(lab.tasks)) {
        throw new Error(`Invalid lab structure: missing id, title, or tasks in lab "${lab.id || 'unknown'}"`);
      }
    }
    
    console.log(`[Labs] Successfully loaded ${loadedLabs.length} lab(s)`);
    labs = loadedLabs;
    return labs;
    
  } catch (error) {
    console.error('[Labs] Failed to load external labs:', error);
    console.log('[Labs] Falling back to default labs');
    labs = [...defaultLabs];
    return labs;
  }
}

export function getLabById(id: string): Lab | undefined {
  return labs.find((lab) => lab.id === id);
}

export function getTaskById(labId: string, taskId: string): LabTask | undefined {
  const lab = getLabById(labId);
  return lab?.tasks.find((task) => task.id === taskId);
}
