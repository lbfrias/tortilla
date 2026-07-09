import { useState, useId } from 'react';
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

const getValidationStatusText = (state: ValidationState): string => {
  switch (state) {
    case 'validating': return 'Validation in progress';
    case 'passed': return 'Validation passed';
    case 'failed': return 'Validation failed';
    default: return '';
  }
};

export function LabPanel({ lab, currentTaskIndex, onTaskChange, onValidate, validationState = 'idle', taskValidations = {} }: LabPanelProps) {
  const [showHints, setShowHints] = useState(false);
  const [hintsRevealed, setHintsRevealed] = useState(0);
  const hintsId = useId();
  const validationStatusId = useId();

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
    <div className="lab-panel" role="region" aria-label="Lab instructions">
      <div className="lab-panel-header">
        <div className="lab-info">
          <h2>{lab.title}</h2>
          <span className="lab-progress" aria-live="polite">
            Task {currentTaskIndex + 1} of {lab.tasks.length}
          </span>
        </div>
        <div className="task-selector" role="tablist" aria-label="Task navigation">
          {lab.tasks.map((task, index) => {
            const taskState = taskValidations[task.id];
            const isActive = index === currentTaskIndex;
            let stateClass = '';
            let statusLabel = '';
            if (isActive) {
              stateClass = 'active';
              statusLabel = ', current task';
            } else if (taskState === 'passed') {
              stateClass = 'passed';
              statusLabel = ', completed';
            } else if (taskState === 'failed') {
              stateClass = 'failed';
              statusLabel = ', needs attention';
            }
            return (
              <button
                key={task.id}
                role="tab"
                className={`task-dot ${stateClass}`}
                onClick={() => onTaskChange(index)}
                aria-label={`Task ${index + 1}: ${task.title}${statusLabel}`}
                aria-selected={isActive}
                aria-current={isActive ? 'step' : undefined}
                tabIndex={isActive ? 0 : -1}
              >
                {index + 1}
              </button>
            );
          })}
        </div>
      </div>

      <div className="lab-panel-content" role="tabpanel" aria-label={`Task ${currentTaskIndex + 1}: ${currentTask.title}`}>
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
              aria-expanded={showHints}
              aria-controls={hintsId}
              aria-label={showHints ? 'Hide hints' : `Show hints (${currentTask.hints.length} available)`}
            >
              {showHints ? '▼ Hide Hints' : '► Show Hints'}
            </button>

            {showHints && (
              <div id={hintsId} className="hints-content" role="region" aria-label="Hints">
                {currentTask.hints.slice(0, hintsRevealed).map((hint, index) => (
                  <div key={index} className="hint">
                    <span className="hint-number">Hint {index + 1}:</span> {hint}
                  </div>
                ))}
                {hintsRevealed < currentTask.hints.length && (
                  <button 
                    className="reveal-hint-button" 
                    onClick={handleRevealHint}
                    aria-label={`Reveal hint ${hintsRevealed + 1} of ${currentTask.hints.length}`}
                  >
                    Reveal Hint {hintsRevealed + 1}
                  </button>
                )}
              </div>
            )}
          </div>
        )}
      </div>

      <div className="lab-panel-footer">
        <div className="nav-buttons" role="group" aria-label="Task navigation controls">
          <button
            className="nav-button"
            onClick={handlePrevious}
            disabled={isFirstTask}
            aria-label={isFirstTask ? 'No previous task' : `Go to previous task: ${lab.tasks[currentTaskIndex - 1]?.title}`}
          >
            ← Previous
          </button>
          <button
            className="nav-button"
            onClick={handleNext}
            disabled={isLastTask}
            aria-label={isLastTask ? 'No next task' : `Go to next task: ${lab.tasks[currentTaskIndex + 1]?.title}`}
          >
            Next →
          </button>
        </div>

        {currentTask.validation && onValidate && (
          <>
            <div 
              id={validationStatusId}
              className="sr-only" 
              role="status" 
              aria-live="polite"
              aria-atomic="true"
            >
              {getValidationStatusText(validationState)}
            </div>
            <button
              className={`validate-button ${validationState}`}
              onClick={() => onValidate(currentTask)}
              disabled={validationState === 'validating'}
              aria-busy={validationState === 'validating'}
              aria-describedby={validationStatusId}
              aria-label={
                validationState === 'validating' ? 'Validating task, please wait' :
                validationState === 'passed' ? 'Validation passed, click to validate again' :
                validationState === 'failed' ? 'Validation failed, click to try again' :
                'Validate current task'
              }
            >
              {validationState === 'validating' && '⟳ Validating...'}
              {validationState === 'passed' && '✓ Passed'}
              {validationState === 'failed' && '✗ Failed'}
              {validationState === 'idle' && '✓ Validate'}
            </button>
          </>
        )}
      </div>
    </div>
  );
}
