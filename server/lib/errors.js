export class HttpError extends Error {
  constructor(status, message, code = undefined) {
    super(message);
    this.status = status;
    this.code = code;
  }
}

export function asyncHandler(fn) {
  return (req, res, next) => Promise.resolve(fn(req, res, next)).catch(next);
}

export function notFound(req, res) {
  res.status(404).json({ error: 'Not found' });
}

export function errorHandler(error, req, res, _next) {
  if (error instanceof HttpError) {
    return res.status(error.status).json({
      error: error.message,
      code: error.code,
    });
  }
  if (error?.code === '23505') {
    return res.status(409).json({ error: 'That value is already in use.' });
  }
  console.error('[api]', error);
  res.status(500).json({ error: 'Something went wrong.' });
}
