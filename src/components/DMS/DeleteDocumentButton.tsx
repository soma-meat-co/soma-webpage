"use client";

import { useState, useTransition } from "react";
import { Trash2 } from "lucide-react";

import { softDeleteDocument } from "@/app/portal/documents/documents.actions";
import { DmsDialog, DmsDialogNote } from "@/components/DMS/DmsDialog";
import { Button } from "@/components/ui/button";
import { isAdminRole } from "@/lib/core/auth/roles";
import { useUser } from "@/lib/core/context/userContext";

interface DeleteDocumentButtonProps {
    documentId: string;
    /** Nombre del documento, para el título del diálogo. */
    name: string;
}

/**
 * Botón "Eliminar" de un documento, con diálogo de confirmación
 * ({@link DmsDialog}). Solo se muestra a admins.
 *
 * Es soft delete: `softDeleteDocument` marca el documento como eliminado y lo
 * saca de su carpeta. Esconder el botón es solo presentación: el RPC
 * `soft_delete_document()` rechaza en la base a quien no es admin.
 *
 * @param documentId - id del documento
 * @param name - nombre del documento
 * @returns el botón, o `null` si el usuario no es admin
 * @example
 * <DeleteDocumentButton documentId={document.id} name={document.name} />
 */
export function DeleteDocumentButton({ documentId, name }: DeleteDocumentButtonProps) {
    const { user } = useUser();
    const [open, setOpen] = useState(false);
    const [isPending, startTransition] = useTransition();
    const [errorMessage, setErrorMessage] = useState<string | null>(null);

    if (!user || !isAdminRole(user.role)) return null;

    /**
     * Abre o cierra el diálogo. Al abrir, limpia el error anterior.
     *
     * @param nextOpen - `true` para abrir
     * @example
     * <DmsDialog onOpenChange={handleOpenChange} />
     */
    function handleOpenChange(nextOpen: boolean) {
        setOpen(nextOpen);
        if (nextOpen) setErrorMessage(null);
    }

    /**
     * Elimina el documento y cierra el diálogo, o muestra el error.
     *
     * @example
     * <DmsDialog onSubmit={handleDelete} />
     */
    function handleDelete() {
        setErrorMessage(null);
        startTransition(async () => {
            const result = await softDeleteDocument(documentId);
            if (!result.ok) {
                setErrorMessage(result.message);
                return;
            }
            setOpen(false);
        });
    }

    return (
        <DmsDialog
            open={open}
            onOpenChange={handleOpenChange}
            trigger={
                <Button
                    variant="outline"
                    aria-label={`Eliminar documento ${name}`}
                    className="h-11 shrink-0 border-soma-gray px-3 text-soma-red shadow-soma md:h-9"
                >
                    <Trash2 aria-hidden />
                    <span className="sr-only sm:not-sr-only">Eliminar</span>
                </Button>
            }
            icon={Trash2}
            eyebrow="Eliminar documento"
            title={name}
            onSubmit={handleDelete}
            submitLabel="Eliminar"
            pendingLabel="Eliminando..."
            isPending={isPending}
            errorMessage={errorMessage}
        >
            <DmsDialogNote>
                El documento deja de aparecer para todos y sale de su carpeta. Se puede recuperar, pero hay que volver a asignarle su carpeta.
            </DmsDialogNote>
        </DmsDialog>
    );
}
