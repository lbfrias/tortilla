import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi } from 'vitest';
import { LabPanel } from '../../src/components/LabPanel';
import { Lab, LabTask } from '../../src/content/labs';

const mockLab: Lab = {
  id: 'test-lab',
  title: 'Test Lab',
  description: 'A test lab',
  estimatedMinutes: 15,
  tasks: [
    {
      id: 'task-1',
      title: 'First Task',
      instructions: '## Instructions\n\nDo this first.',
      hints: ['Hint 1', 'Hint 2'],
      validation: {
        command: 'echo PASS',
        expectedOutput: 'PASS',
      },
    },
    {
      id: 'task-2',
      title: 'Second Task',
      instructions: 'Second task instructions.',
      hints: ['Another hint'],
      validation: {
        command: 'echo OK',
        expectedOutput: 'OK',
      },
    },
    {
      id: 'task-3',
      title: 'Third Task',
      instructions: 'Third task instructions.',
      hints: [],
    },
  ],
};

describe('LabPanel', () => {
  const defaultProps = {
    lab: mockLab,
    currentTaskIndex: 0,
    onTaskChange: vi.fn(),
  };

  it('renders lab title', () => {
    render(<LabPanel {...defaultProps} />);
    expect(screen.getByText('Test Lab')).toBeInTheDocument();
  });

  it('renders current task title', () => {
    render(<LabPanel {...defaultProps} />);
    expect(screen.getByText('First Task')).toBeInTheDocument();
  });

  it('renders task progress indicator', () => {
    render(<LabPanel {...defaultProps} currentTaskIndex={1} />);
    expect(screen.getByText('Task 2 of 3')).toBeInTheDocument();
  });

  it('renders markdown instructions', () => {
    render(<LabPanel {...defaultProps} />);
    // ReactMarkdown renders h2 elements
    expect(screen.getByRole('heading', { name: 'Instructions' })).toBeInTheDocument();
    expect(screen.getByText('Do this first.')).toBeInTheDocument();
  });

  it('shows task navigation dots', () => {
    const { container } = render(<LabPanel {...defaultProps} />);
    const dots = container.querySelectorAll('.task-dot');
    expect(dots).toHaveLength(3);
  });

  it('marks current task dot as active', () => {
    const { container } = render(<LabPanel {...defaultProps} currentTaskIndex={1} />);
    const dots = container.querySelectorAll('.task-dot');
    expect(dots[0]).not.toHaveClass('active');
    expect(dots[1]).toHaveClass('active');
    expect(dots[2]).not.toHaveClass('active');
  });

  it('calls onTaskChange when clicking task dot', async () => {
    const user = userEvent.setup();
    const onTaskChange = vi.fn();
    
    render(<LabPanel {...defaultProps} onTaskChange={onTaskChange} />);

    const dots = screen.getAllByRole('button', { name: /./i }).filter(
      btn => btn.classList.contains('task-dot')
    );
    await user.click(dots[2]); // Click third task dot

    expect(onTaskChange).toHaveBeenCalledWith(2);
  });

  it('shows validation button when task has validation and onValidate provided', () => {
    render(<LabPanel {...defaultProps} onValidate={() => {}} />);
    expect(screen.getByRole('button', { name: /validate/i })).toBeInTheDocument();
  });

  it('does not show validation button without onValidate', () => {
    render(<LabPanel {...defaultProps} />);
    expect(screen.queryByRole('button', { name: /validate/i })).not.toBeInTheDocument();
  });

  it('does not show validation button for task without validation', () => {
    render(
      <LabPanel
        {...defaultProps}
        currentTaskIndex={2} // Third task has no validation
        onValidate={() => {}}
      />
    );
    expect(screen.queryByRole('button', { name: /validate/i })).not.toBeInTheDocument();
  });

  it('shows idle validation state', () => {
    render(
      <LabPanel {...defaultProps} onValidate={() => {}} validationState="idle" />
    );
    expect(screen.getByRole('button', { name: /✓ Validate/i })).toBeInTheDocument();
  });

  it('shows validating state', () => {
    render(
      <LabPanel {...defaultProps} onValidate={() => {}} validationState="validating" />
    );
    expect(screen.getByRole('button', { name: /validating/i })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /validating/i })).toBeDisabled();
  });

  it('shows passed validation state', () => {
    render(
      <LabPanel {...defaultProps} onValidate={() => {}} validationState="passed" />
    );
    expect(screen.getByRole('button', { name: /✓ Passed/i })).toBeInTheDocument();
  });

  it('shows failed validation state', () => {
    render(
      <LabPanel {...defaultProps} onValidate={() => {}} validationState="failed" />
    );
    expect(screen.getByRole('button', { name: /✗ Failed/i })).toBeInTheDocument();
  });

  it('calls onValidate when validate button clicked', async () => {
    const user = userEvent.setup();
    const onValidate = vi.fn();
    
    render(<LabPanel {...defaultProps} onValidate={onValidate} />);

    await user.click(screen.getByRole('button', { name: /validate/i }));

    expect(onValidate).toHaveBeenCalledWith(mockLab.tasks[0]);
  });

  it('shows task validation status in dots', () => {
    const { container } = render(
      <LabPanel
        {...defaultProps}
        taskValidations={{
          'task-1': 'passed',
          'task-2': 'failed',
        }}
      />
    );

    const dots = container.querySelectorAll('.task-dot');
    expect(dots[0]).toHaveClass('active'); // Current task
    expect(dots[1]).toHaveClass('failed');
    // Note: task-3 has no validation state
  });

  it('shows Previous and Next buttons', () => {
    render(<LabPanel {...defaultProps} currentTaskIndex={1} />);
    expect(screen.getByRole('button', { name: /previous/i })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /next/i })).toBeInTheDocument();
  });

  it('disables Previous button on first task', () => {
    render(<LabPanel {...defaultProps} currentTaskIndex={0} />);
    expect(screen.getByRole('button', { name: /previous/i })).toBeDisabled();
  });

  it('disables Next button on last task', () => {
    render(<LabPanel {...defaultProps} currentTaskIndex={2} />);
    expect(screen.getByRole('button', { name: /next/i })).toBeDisabled();
  });

  it('calls onTaskChange when clicking Previous', async () => {
    const user = userEvent.setup();
    const onTaskChange = vi.fn();
    
    render(<LabPanel {...defaultProps} currentTaskIndex={1} onTaskChange={onTaskChange} />);

    await user.click(screen.getByRole('button', { name: /previous/i }));

    expect(onTaskChange).toHaveBeenCalledWith(0);
  });

  it('calls onTaskChange when clicking Next', async () => {
    const user = userEvent.setup();
    const onTaskChange = vi.fn();
    
    render(<LabPanel {...defaultProps} currentTaskIndex={0} onTaskChange={onTaskChange} />);

    await user.click(screen.getByRole('button', { name: /next/i }));

    expect(onTaskChange).toHaveBeenCalledWith(1);
  });

  it('shows hints toggle button when task has hints', () => {
    render(<LabPanel {...defaultProps} />);
    expect(screen.getByRole('button', { name: /show hints/i })).toBeInTheDocument();
  });

  it('does not show hints toggle when task has no hints', () => {
    render(<LabPanel {...defaultProps} currentTaskIndex={2} />);
    expect(screen.queryByRole('button', { name: /hints/i })).not.toBeInTheDocument();
  });

  it('toggles hints visibility', async () => {
    const user = userEvent.setup();
    render(<LabPanel {...defaultProps} />);

    // Initially hidden
    expect(screen.queryByText(/Reveal Hint/)).not.toBeInTheDocument();

    // Show hints
    await user.click(screen.getByRole('button', { name: /show hints/i }));
    
    expect(screen.getByRole('button', { name: /hide hints/i })).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /reveal hint 1/i })).toBeInTheDocument();
  });

  it('reveals hints one by one', async () => {
    const user = userEvent.setup();
    render(<LabPanel {...defaultProps} />);

    // Show hints section
    await user.click(screen.getByRole('button', { name: /show hints/i }));

    // No hints revealed yet
    expect(screen.queryByText('Hint 1')).not.toBeInTheDocument();

    // Reveal first hint
    await user.click(screen.getByRole('button', { name: /reveal hint 1/i }));
    expect(screen.getByText('Hint 1')).toBeInTheDocument();
    expect(screen.getByRole('button', { name: /reveal hint 2/i })).toBeInTheDocument();

    // Reveal second hint
    await user.click(screen.getByRole('button', { name: /reveal hint 2/i }));
    expect(screen.getByText('Hint 2')).toBeInTheDocument();
    expect(screen.queryByRole('button', { name: /reveal hint/i })).not.toBeInTheDocument();
  });
});
