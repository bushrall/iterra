"""Errors the API answers with.

Every error body keeps the `detail` field clients already read. Errors raised
through ApiError also carry a stable `code`, which the app translates: the
English `detail` is for developers and logs, not for the screen.
"""


class ApiError(Exception):
    def __init__(self, status_code: int, code: str, detail: str, *, extra: dict | None = None) -> None:
        super().__init__(detail)
        self.status_code = status_code
        self.code = code
        self.detail = detail
        self.extra = extra or {}


def not_found(what: str) -> ApiError:
    return ApiError(404, "not_found", f"{what} not found.")


def conflict(code: str, detail: str, **extra) -> ApiError:
    return ApiError(409, code, detail, extra=extra)


def forbidden(code: str, detail: str) -> ApiError:
    return ApiError(403, code, detail)


def invalid(code: str, detail: str) -> ApiError:
    return ApiError(422, code, detail)
