import { render, screen, fireEvent } from '@testing-library/react';
import { describe, it, expect } from 'vitest';
import { SplitPane } from '../../src/components/SplitPane';

describe('SplitPane', () => {
  it('renders left and right panels', () => {
    render(
      <SplitPane
        left={<div>Left Content</div>}
        right={<div>Right Content</div>}
      />
    );

    expect(screen.getByText('Left Content')).toBeInTheDocument();
    expect(screen.getByText('Right Content')).toBeInTheDocument();
  });

  it('respects default left width', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
        defaultLeftWidth={60}
      />
    );

    const leftPane = container.querySelector('.split-pane-left') as HTMLElement;
    expect(leftPane.style.width).toBe('60%');
  });

  it('uses 50% as default left width', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    const leftPane = container.querySelector('.split-pane-left') as HTMLElement;
    expect(leftPane.style.width).toBe('50%');
  });

  it('right pane width is complement of left', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
        defaultLeftWidth={30}
      />
    );

    const rightPane = container.querySelector('.split-pane-right') as HTMLElement;
    expect(rightPane.style.width).toBe('70%');
  });

  it('renders divider between panes', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    expect(container.querySelector('.split-pane-divider')).toBeInTheDocument();
  });

  it('divider has tooltip for double-click reset', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    const divider = container.querySelector('.split-pane-divider');
    expect(divider).toHaveAttribute('title', 'Double-click to reset to 50/50');
  });

  it('resets to 50/50 on double-click', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
        defaultLeftWidth={70}
      />
    );

    const divider = container.querySelector('.split-pane-divider') as HTMLElement;
    const leftPane = container.querySelector('.split-pane-left') as HTMLElement;

    // Initially 70%
    expect(leftPane.style.width).toBe('70%');

    // Double-click to reset
    fireEvent.doubleClick(divider);

    // Should reset to 50%
    expect(leftPane.style.width).toBe('50%');
  });

  it('adds dragging class when mouse down on divider', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    const divider = container.querySelector('.split-pane-divider') as HTMLElement;

    fireEvent.mouseDown(divider);

    expect(divider).toHaveClass('dragging');
  });

  it('removes dragging class on mouse up', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    const divider = container.querySelector('.split-pane-divider') as HTMLElement;

    fireEvent.mouseDown(divider);
    expect(divider).toHaveClass('dragging');

    fireEvent.mouseUp(document);
    expect(divider).not.toHaveClass('dragging');
  });

  it('renders with split-pane container class', () => {
    const { container } = render(
      <SplitPane
        left={<div>Left</div>}
        right={<div>Right</div>}
      />
    );

    expect(container.querySelector('.split-pane')).toBeInTheDocument();
  });

  it('preserves children content', () => {
    render(
      <SplitPane
        left={
          <div>
            <h1>Left Header</h1>
            <p>Left paragraph</p>
          </div>
        }
        right={
          <div>
            <h2>Right Header</h2>
            <span>Right span</span>
          </div>
        }
      />
    );

    expect(screen.getByText('Left Header')).toBeInTheDocument();
    expect(screen.getByText('Left paragraph')).toBeInTheDocument();
    expect(screen.getByText('Right Header')).toBeInTheDocument();
    expect(screen.getByText('Right span')).toBeInTheDocument();
  });
});
