import { useState } from 'react';
import ReactMarkdown from 'react-markdown';
import remarkGfm from 'remark-gfm';
import { Lab, LabTask } from '../content/labs';
import './LabPanel.css';

type ValidationState = 'idle' | 'validating' | 'passed' | 'failed';
type TaskValidationMap = Record<string, 'passed' | 'failed'>;

interface LabPanelProps {
  lab: Lab;
  currentTaskIndex: number;
  onTaskChange: (index: number) => void;
  onValidate?: (task: LabTask) => void;
  validationState?: ValidationState;
  taskValidations?: TaskValidationMap;
}

export function LabPanel({ lab, currentTaskIndex, onTaskChange, onValidate, validationState = 'idle', taskValidations = {} }: LabPanelProps) {
  const [showHints, setShowHints] = useState(false);
  const [hintsRevealed, setHintsRevealed] = useState(0);

  const currentTask = lab.tasks[currentTaskIndex];
  const isFirstTask = currentTaskIndex === 0;
  const isLastTask = currentTaskIndex === lab.tasks.length - 1;

  const handlePrevious = () => {
    if (!isFirstTask) {
      onTaskChange(currentTaskIndex - 1);
      setShowHints(false);
      setHintsRevealed(0);
    }
  };

  const handleNext = () => {
    if (!isLastTask) {
      onTaskChange(currentTaskIndex + 1);
      setShowHints(false);
      setHintsRevealed(0);
    }
  };

  const handleRevealHint = () => {
    if (hintsRevealed < currentTask.hints.length) {
      setHintsRevealed(hintsRevealed + 1);
    }
  };

  return (
    <div className="lab-panel">
      <div className="lab-panel-header">
        <div className="lab-info">
          <h2>{lab.title}</h2>
          <span className="lab-progress">
            Task {currentTaskIndex + 1} of {lab.tasks.length}
          </span>
        </div>
        <div className="task-selector">
          {lab.tasks.map((task, index) => {
            const taskState = taskValidations[task.id];
            let stateClass = '';
            if (index === currentTaskIndex) {
              stateClass = 'active';
            } else if (taskState === 'passed') {
              stateClass = 'passed';
            } else if (taskState === 'failed') {
              stateClass = 'failed';
            }
            return (
              <button
                key={task.id}
                className={`task-dot ${stateClass}`}
                onClick={() => onTaskChange(index)}
                title={task.title}
              >
                {index + 1}
              </button>
            );
          })}
        </div>
      </div>

      <div className="lab-panel-content">
        <div className="task-header">
          <h3>{currentTask.title}</h3>
        </div>

        <div className="task-instructions">
          <ReactMarkdown remarkPlugins={[remarkGfm]}>
            {currentTask.instructions}
          </ReactMarkdown>
        </div>

        {currentTask.hints && currentTask.hints.length > 0 && (
          <div className="task-hints">
            <button
              className="hints-toggle"
              onClick={() => setShowHints(!showHints)}
            >
              {showHints ? '▼ Hide Hints' : '► Show Hints'}
            </button>

            {showHints && (
              <div className="hints-content">
                {currentTask.hints.slice(0, hintsRevealed).map((hint, index) => (
                  <div key={index} className="hint">
                    <span className="hint-number">Hint {index + 1}:</span> {hint}
                  </div>
                ))}
                {hintsRevealed < currentTask.hints.length && (
                  <button className="reveal-hint-button" onClick={handleRevealHint}>
                    Reveal Hint {hintsRevealed + 1}
                  </button>
                )}
              </div>
            )}
          </div>
        )}
      </div>

      <div className="lab-panel-footer">
        <div className="nav-buttons">
          <button
            className="nav-button"
            onClick={handlePrevious}
            disabled={isFirstTask}
          >
            ← Previous
          </button>
          <button
            className="nav-button"
            onClick={handleNext}
            disabled={isLastTask}
          >
            Next →
          </button>
        </div>

        {currentTask.validation && onValidate && (
          <button
            className={`validate-button ${validationState}`}
            onClick={() => onValidate(currentTask)}
            disabled={validationState === 'validating'}
          >
            {validationState === 'validating' && '⟳ Validating...'}
            {validationState === 'passed' && '✓ Passed'}
            {validationState === 'failed' && '✗ Failed'}
            {validationState === 'idle' && '✓ Validate'}
          </button>
        )}
      </div>
    </div>
  );
}
