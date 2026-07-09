import './LoadingSkeleton.css';

interface LoadingSkeletonProps {
  type?: 'text' | 'title' | 'paragraph' | 'card';
  lines?: number;
  className?: string;
}

/**
 * Animated loading skeleton for content placeholders
 */
export function LoadingSkeleton({ 
  type = 'text', 
  lines = 1, 
  className = '' 
}: LoadingSkeletonProps) {
  if (type === 'paragraph') {
    return (
      <div className={`skeleton-container ${className}`}>
        {Array.from({ length: lines }).map((_, i) => (
          <div 
            key={i} 
            className="skeleton skeleton-text" 
            style={{ width: i === lines - 1 ? '60%' : '100%' }}
          />
        ))}
      </div>
    );
  }

  if (type === 'card') {
    return (
      <div className={`skeleton-card ${className}`}>
        <div className="skeleton skeleton-title" style={{ width: '70%' }} />
        <div className="skeleton skeleton-text" />
        <div className="skeleton skeleton-text" />
        <div className="skeleton skeleton-text" style={{ width: '40%' }} />
      </div>
    );
  }

  if (type === 'title') {
    return <div className={`skeleton skeleton-title ${className}`} />;
  }

  return <div className={`skeleton skeleton-text ${className}`} />;
}

/**
 * Loading skeleton specifically for lab content
 */
export function LabLoadingSkeleton() {
  return (
    <div className="lab-loading-skeleton">
      <div className="skeleton-header">
        <div className="skeleton skeleton-title" style={{ width: '60%' }} />
        <div className="skeleton skeleton-text" style={{ width: '30%', marginTop: '8px' }} />
      </div>
      
      <div className="skeleton-content">
        <div className="skeleton skeleton-title" style={{ width: '40%', marginTop: '24px' }} />
        <LoadingSkeleton type="paragraph" lines={4} />
        
        <div className="skeleton skeleton-title" style={{ width: '50%', marginTop: '24px' }} />
        <LoadingSkeleton type="paragraph" lines={3} />
      </div>
      
      <div className="skeleton-footer">
        <div className="skeleton skeleton-button" />
      </div>
    </div>
  );
}
