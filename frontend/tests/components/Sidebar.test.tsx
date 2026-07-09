import { render, screen } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { describe, it, expect, vi } from 'vitest';
import { Sidebar } from '../../src/components/Sidebar';
import { Lab } from '../../src/content/labs';

const mockLabs: Lab[] = [
  {
    id: 'lab-1',
    title: 'Getting Started',
    description: 'Introduction lab',
    estimatedMinutes: 10,
    tasks: [
      { id: 'task-1', title: 'Task 1', instructions: 'Instructions', hints: [] },
      { id: 'task-2', title: 'Task 2', instructions: 'Instructions', hints: [] },
    ],
  },
  {
    id: 'lab-2',
    title: 'Advanced Topics',
    description: 'Advanced lab',
    estimatedMinutes: 30,
    tasks: [
      { id: 'task-1', title: 'Task 1', instructions: 'Instructions', hints: [] },
      { id: 'task-2', title: 'Task 2', instructions: 'Instructions', hints: [] },
      { id: 'task-3', title: 'Task 3', instructions: 'Instructions', hints: [] },
    ],
  },
];

describe('Sidebar', () => {
  const defaultProps = {
    isOpen: true,
    onToggle: vi.fn(),
    labs: mockLabs,
    currentLab: mockLabs[0],
    onLabChange: vi.fn(),
  };

  it('renders lab list', () => {
    render(<Sidebar {...defaultProps} />);

    expect(screen.getByText('Getting Started')).toBeInTheDocument();
    expect(screen.getByText('Advanced Topics')).toBeInTheDocument();
  });

  it('shows modules heading', () => {
    render(<Sidebar {...defaultProps} />);
    expect(screen.getByText('Modules')).toBeInTheDocument();
  });

  it('applies open class when isOpen is true', () => {
    const { container } = render(<Sidebar {...defaultProps} isOpen={true} />);
    expect(container.querySelector('.sidebar.open')).toBeInTheDocument();
  });

  it('does not apply open class when isOpen is false', () => {
    const { container } = render(<Sidebar {...defaultProps} isOpen={false} />);
    expect(container.querySelector('.sidebar.open')).not.toBeInTheDocument();
    expect(container.querySelector('.sidebar')).toBeInTheDocument();
  });

  it('calls onToggle when close button is clicked', async () => {
    const user = userEvent.setup();
    const onToggle = vi.fn();
    
    render(<Sidebar {...defaultProps} onToggle={onToggle} />);

    await user.click(screen.getByRole('button', { name: /close module navigation/i }));

    expect(onToggle).toHaveBeenCalledTimes(1);
  });

  it('handles lab selection', async () => {
    const user = userEvent.setup();
    const onLabChange = vi.fn();
    
    render(<Sidebar {...defaultProps} onLabChange={onLabChange} />);

    await user.click(screen.getByText('Advanced Topics'));

    expect(onLabChange).toHaveBeenCalledWith('lab-2');
  });

  it('highlights current lab', () => {
    const { container } = render(<Sidebar {...defaultProps} currentLab={mockLabs[0]} />);

    const buttons = container.querySelectorAll('.sidebar-item');
    expect(buttons[0]).toHaveClass('active');
    expect(buttons[1]).not.toHaveClass('active');
  });

  it('shows task count for each lab', () => {
    render(<Sidebar {...defaultProps} />);

    expect(screen.getByText('2 tasks • 10 min')).toBeInTheDocument();
    expect(screen.getByText('3 tasks • 30 min')).toBeInTheDocument();
  });

  it('shows lab numbers', () => {
    render(<Sidebar {...defaultProps} />);

    expect(screen.getByText('1')).toBeInTheDocument();
    expect(screen.getByText('2')).toBeInTheDocument();
  });

  it('renders correct structure with header and nav', () => {
    const { container } = render(<Sidebar {...defaultProps} />);

    expect(container.querySelector('.sidebar-header')).toBeInTheDocument();
    expect(container.querySelector('.sidebar-nav')).toBeInTheDocument();
  });

  it('switches active highlight when currentLab changes', () => {
    const { container, rerender } = render(
      <Sidebar {...defaultProps} currentLab={mockLabs[0]} />
    );

    let buttons = container.querySelectorAll('.sidebar-item');
    expect(buttons[0]).toHaveClass('active');
    expect(buttons[1]).not.toHaveClass('active');

    rerender(<Sidebar {...defaultProps} currentLab={mockLabs[1]} />);

    buttons = container.querySelectorAll('.sidebar-item');
    expect(buttons[0]).not.toHaveClass('active');
    expect(buttons[1]).toHaveClass('active');
  });
});
