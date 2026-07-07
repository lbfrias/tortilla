import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import type { Lab, LabTask, LabPack } from '../../src/content/labs';

// We need to reset modules between tests to handle import.meta.env changes
// The labs module has mutable state (labs array) that needs resetting

describe('labs content loader', () => {
  const originalFetch = global.fetch;
  
  beforeEach(() => {
    vi.resetModules();
    vi.stubGlobal('fetch', vi.fn());
    // Reset console methods to suppress expected log output
    vi.spyOn(console, 'log').mockImplementation(() => {});
    vi.spyOn(console, 'warn').mockImplementation(() => {});
    vi.spyOn(console, 'error').mockImplementation(() => {});
  });

  afterEach(() => {
    global.fetch = originalFetch;
    vi.restoreAllMocks();
  });

  describe('defaultLabs structure', () => {
    it('should have valid default labs when no VITE_LABS_URL is set', async () => {
      vi.stubEnv('VITE_LABS_URL', '');
      
      const { defaultLabs, loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();
      
      expect(result).toEqual(defaultLabs);
      expect(result.length).toBeGreaterThan(0);
    });

    it('should have correct structure for default labs', async () => {
      const { defaultLabs } = await import('../../src/content/labs');
      
      expect(defaultLabs).toBeInstanceOf(Array);
      expect(defaultLabs.length).toBe(2);
      
      // First lab: Getting Started
      const gettingStarted = defaultLabs[0];
      expect(gettingStarted.id).toBe('getting-started');
      expect(gettingStarted.title).toBe('Getting Started');
      expect(gettingStarted.description).toBeTruthy();
      expect(gettingStarted.estimatedMinutes).toBe(5);
      expect(gettingStarted.useRealValidation).toBe(false);
      expect(gettingStarted.tasks).toBeInstanceOf(Array);
      expect(gettingStarted.tasks.length).toBe(2);
      
      // Second lab: Environment Check
      const envCheck = defaultLabs[1];
      expect(envCheck.id).toBe('environment-check');
      expect(envCheck.title).toBe('Environment Check');
    });

    it('should have valid LabTask structure in default labs', async () => {
      const { defaultLabs } = await import('../../src/content/labs');
      
      const task = defaultLabs[0].tasks[0];
      
      expect(task.id).toBe('welcome');
      expect(task.title).toBe('Welcome to the Lab');
      expect(task.instructions).toBeTruthy();
      expect(task.hints).toBeInstanceOf(Array);
      expect(task.hints.length).toBeGreaterThan(0);
      expect(task.validation).toBeDefined();
      expect(task.validation?.command).toBeTruthy();
      expect(task.validation?.expectedOutput).toBeTruthy();
    });
  });

  describe('Lab and LabTask interface structure', () => {
    it('Lab interface should have required fields', async () => {
      const { defaultLabs } = await import('../../src/content/labs');
      
      for (const lab of defaultLabs) {
        expect(lab).toHaveProperty('id');
        expect(lab).toHaveProperty('title');
        expect(lab).toHaveProperty('description');
        expect(lab).toHaveProperty('estimatedMinutes');
        expect(lab).toHaveProperty('tasks');
        
        expect(typeof lab.id).toBe('string');
        expect(typeof lab.title).toBe('string');
        expect(typeof lab.description).toBe('string');
        expect(typeof lab.estimatedMinutes).toBe('number');
        expect(Array.isArray(lab.tasks)).toBe(true);
      }
    });

    it('LabTask interface should have required fields', async () => {
      const { defaultLabs } = await import('../../src/content/labs');
      
      for (const lab of defaultLabs) {
        for (const task of lab.tasks) {
          expect(task).toHaveProperty('id');
          expect(task).toHaveProperty('title');
          expect(task).toHaveProperty('instructions');
          expect(task).toHaveProperty('hints');
          
          expect(typeof task.id).toBe('string');
          expect(typeof task.title).toBe('string');
          expect(typeof task.instructions).toBe('string');
          expect(Array.isArray(task.hints)).toBe(true);
        }
      }
    });

    it('LabTask validation should have correct structure when present', async () => {
      const { defaultLabs } = await import('../../src/content/labs');
      
      const taskWithValidation = defaultLabs[0].tasks[0];
      
      expect(taskWithValidation.validation).toBeDefined();
      expect(taskWithValidation.validation).toHaveProperty('command');
      expect(typeof taskWithValidation.validation!.command).toBe('string');
      
      // expectedOutput is optional but present in default labs
      if (taskWithValidation.validation!.expectedOutput !== undefined) {
        expect(typeof taskWithValidation.validation!.expectedOutput).toBe('string');
      }
    });
  });

  describe('loadLabs() with VITE_LABS_URL', () => {
    it('should fetch from URL when VITE_LABS_URL is set', async () => {
      const mockLabs: Lab[] = [
        {
          id: 'test-lab',
          title: 'Test Lab',
          description: 'A test lab',
          estimatedMinutes: 10,
          tasks: [
            {
              id: 'task-1',
              title: 'Task 1',
              instructions: 'Do something',
              hints: ['Hint 1'],
            },
          ],
        },
      ];

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify(mockLabs),
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(global.fetch).toHaveBeenCalledWith('https://example.com/labs.json');
      expect(result).toEqual(mockLabs);
    });

    it('should handle Lab[] array format', async () => {
      const mockLabs: Lab[] = [
        {
          id: 'array-lab',
          title: 'Array Lab',
          description: 'Lab from array',
          estimatedMinutes: 5,
          tasks: [
            {
              id: 'task-1',
              title: 'Task',
              instructions: 'Instructions',
              hints: [],
            },
          ],
        },
      ];

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify(mockLabs),
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(mockLabs);
      expect(result.length).toBe(1);
      expect(result[0].id).toBe('array-lab');
    });

    it('should handle { labs: Lab[] } object format (LabPack)', async () => {
      const mockLabPack: LabPack = {
        name: 'Test Lab Pack',
        version: '1.0.0',
        description: 'A test pack',
        labs: [
          {
            id: 'pack-lab',
            title: 'Pack Lab',
            description: 'Lab from pack',
            estimatedMinutes: 15,
            tasks: [
              {
                id: 'task-1',
                title: 'Task',
                instructions: 'Instructions',
                hints: ['Hint'],
              },
            ],
          },
        ],
      };

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify(mockLabPack),
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(mockLabPack.labs);
      expect(result.length).toBe(1);
      expect(result[0].id).toBe('pack-lab');
    });

    it('should handle LabPack without optional metadata', async () => {
      const mockLabPack = {
        labs: [
          {
            id: 'minimal-pack-lab',
            title: 'Minimal Pack Lab',
            description: 'Lab from minimal pack',
            estimatedMinutes: 5,
            tasks: [
              {
                id: 'task-1',
                title: 'Task',
                instructions: 'Instructions',
                hints: [],
              },
            ],
          },
        ],
      };

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify(mockLabPack),
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result.length).toBe(1);
      expect(result[0].id).toBe('minimal-pack-lab');
    });
  });

  describe('loadLabs() error handling', () => {
    it('should fall back to default labs on fetch error', async () => {
      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockRejectedValue(new Error('Network error'));

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.error).toHaveBeenCalled();
    });

    it('should fall back to default labs on HTTP error', async () => {
      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: false,
        status: 404,
        statusText: 'Not Found',
      } as Response);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.error).toHaveBeenCalled();
    });

    it('should fall back to default labs on invalid JSON', async () => {
      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => 'this is not valid JSON or YAML {{{{',
      } as Response);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.error).toHaveBeenCalled();
    });

    it('should fall back to default labs on invalid lab pack format', async () => {
      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify({ notLabs: 'invalid format' }),
      } as Response);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.error).toHaveBeenCalled();
    });

    it('should fall back to default labs when labs array is empty', async () => {
      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify([]),
      } as Response);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.warn).toHaveBeenCalled();
    });

    it('should fall back to default labs when lab is missing required fields', async () => {
      const invalidLab = {
        id: 'invalid-lab',
        // missing title and tasks
      };

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify([invalidLab]),
      } as Response);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result).toEqual(defaultLabs);
      expect(console.error).toHaveBeenCalled();
    });
  });

  describe('loadLabs() without VITE_LABS_URL', () => {
    it('should return default labs when VITE_LABS_URL is undefined', async () => {
      vi.stubEnv('VITE_LABS_URL', undefined as unknown as string);

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(global.fetch).not.toHaveBeenCalled();
      expect(result).toEqual(defaultLabs);
    });

    it('should return default labs when VITE_LABS_URL is empty string', async () => {
      vi.stubEnv('VITE_LABS_URL', '');

      const { loadLabs, defaultLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(global.fetch).not.toHaveBeenCalled();
      expect(result).toEqual(defaultLabs);
    });
  });

  describe('mutable labs array', () => {
    it('should update the exported labs array after loadLabs()', async () => {
      const mockLabs: Lab[] = [
        {
          id: 'updated-lab',
          title: 'Updated Lab',
          description: 'An updated lab',
          estimatedMinutes: 10,
          tasks: [
            {
              id: 'task-1',
              title: 'Task 1',
              instructions: 'Do something',
              hints: [],
            },
          ],
        },
      ];

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.json');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => JSON.stringify(mockLabs),
      } as Response);

      const labsModule = await import('../../src/content/labs');
      
      // Initially should have default labs
      expect(labsModule.labs.length).toBeGreaterThan(0);
      
      // After loading, should have the new labs
      await labsModule.loadLabs();
      expect(labsModule.labs).toEqual(mockLabs);
    });
  });

  describe('getLabById()', () => {
    it('should return lab by id', async () => {
      const { getLabById, labs } = await import('../../src/content/labs');
      
      const lab = getLabById('getting-started');
      
      expect(lab).toBeDefined();
      expect(lab?.id).toBe('getting-started');
      expect(lab?.title).toBe('Getting Started');
    });

    it('should return undefined for non-existent lab id', async () => {
      const { getLabById } = await import('../../src/content/labs');
      
      const lab = getLabById('non-existent');
      
      expect(lab).toBeUndefined();
    });
  });

  describe('getTaskById()', () => {
    it('should return task by lab id and task id', async () => {
      const { getTaskById } = await import('../../src/content/labs');
      
      const task = getTaskById('getting-started', 'welcome');
      
      expect(task).toBeDefined();
      expect(task?.id).toBe('welcome');
      expect(task?.title).toBe('Welcome to the Lab');
    });

    it('should return undefined for non-existent lab id', async () => {
      const { getTaskById } = await import('../../src/content/labs');
      
      const task = getTaskById('non-existent', 'welcome');
      
      expect(task).toBeUndefined();
    });

    it('should return undefined for non-existent task id', async () => {
      const { getTaskById } = await import('../../src/content/labs');
      
      const task = getTaskById('getting-started', 'non-existent');
      
      expect(task).toBeUndefined();
    });
  });

  describe('YAML format support', () => {
    it('should parse YAML format labs', async () => {
      const yamlContent = `
- id: yaml-lab
  title: YAML Lab
  description: A lab defined in YAML
  estimatedMinutes: 10
  tasks:
    - id: task-1
      title: YAML Task
      instructions: Do something in YAML
      hints:
        - YAML Hint 1
`;

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.yaml');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => yamlContent,
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result.length).toBe(1);
      expect(result[0].id).toBe('yaml-lab');
      expect(result[0].title).toBe('YAML Lab');
      expect(result[0].tasks[0].hints).toContain('YAML Hint 1');
    });

    it('should parse YAML LabPack format', async () => {
      const yamlContent = `
name: YAML Lab Pack
version: "2.0.0"
description: Labs in YAML format
labs:
  - id: yaml-pack-lab
    title: YAML Pack Lab
    description: A lab in YAML pack format
    estimatedMinutes: 20
    tasks:
      - id: task-1
        title: Task 1
        instructions: Instructions
        hints: []
`;

      vi.stubEnv('VITE_LABS_URL', 'https://example.com/labs.yaml');
      vi.mocked(global.fetch).mockResolvedValue({
        ok: true,
        text: async () => yamlContent,
      } as Response);

      const { loadLabs } = await import('../../src/content/labs');
      const result = await loadLabs();

      expect(result.length).toBe(1);
      expect(result[0].id).toBe('yaml-pack-lab');
    });
  });
});
