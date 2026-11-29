import { useSearchParams } from 'react-router-dom';

export function useStatusFilterParam() {
  const [searchParams, setSearchParams] = useSearchParams();
  const statusFilter = (searchParams.get('status') || 'ALL').toUpperCase();

  const setStatusFilter = (nextStatus) => {
    const next = new URLSearchParams(searchParams);
    if (!nextStatus || nextStatus === 'ALL') {
      next.delete('status');
    } else {
      next.set('status', nextStatus);
    }
    setSearchParams(next, { replace: true });
  };

  return { statusFilter, setStatusFilter, searchParams, setSearchParams };
}
