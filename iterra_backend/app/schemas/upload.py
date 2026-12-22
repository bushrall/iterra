"""Response schema of the image upload endpoint."""

from pydantic import BaseModel, Field


class UploadedImage(BaseModel):
    """One stored image. `secure_url` is what goes into a listing's `image_refs`."""

    secure_url: str = Field(description="HTTPS URL of the image on Cloudinary.")
    public_id: str = Field(description="Cloudinary public id (folder/name).")
    width: int
    height: int
    bytes: int
    format: str


class UploadResult(BaseModel):
    """Body of POST /uploads/images, in the order the files were sent."""

    items: list[UploadedImage]
