
export type Json = string | number | boolean | null | { [key: string]: Json | undefined } | Json[]

export type Database = {
  
  "graphql_public": {
          Tables: {
            [_ in never]: never
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "graphql":
{ Args: { "extensions"?: Json,"operationName"?: string,"query"?: string,"variables"?: Json }; Returns: Json
                           }
          }
          Enums: {
            [_ in never]: never
          }
          CompositeTypes: {
            [_ in never]: never
          }
        },"public": {
          Tables: {
            "areas": {
                  Row: {
                    "created_at": string | null,"created_by": string | null,"id": string,"name": string
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string | null,"created_by"?: string | null,"id"?: string,"name": string
                  }
                  Update: {
                    "created_at"?: string | null,"created_by"?: string | null,"id"?: string,"name"?: string
                  }
                  Relationships: [
                    
                  ]
                },"document_access_log": {
                  Row: {
                    "access_type": string,"accessed_at": string,"document_id": string,"document_name": string,"id": number,"user_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "access_type": string,"accessed_at"?: string,"document_id": string,"document_name": string,"id"?: never,"user_id": string
                  }
                  Update: {
                    "access_type"?: string,"accessed_at"?: string,"document_id"?: string,"document_name"?: string,"id"?: never,"user_id"?: string
                  }
                  Relationships: [
                    
                  ]
                },"document_areas": {
                  Row: {
                    "area_id": string,"document_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "area_id": string,"document_id": string
                  }
                  Update: {
                    "area_id"?: string,"document_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "document_areas_area_id_fkey"
      columns: ["area_id"]
isOneToOne: false
      referencedRelation: "areas"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "document_areas_document_id_fkey"
      columns: ["document_id"]
isOneToOne: false
      referencedRelation: "documents"
      referencedColumns: ["id"]
    }
                  ]
                },"documents": {
                  Row: {
                    "created_at": string | null,"deleted_at": string | null,"deleted_by": string | null,"description": string | null,"file_path": string,"file_size": number,"file_type": string,"folder_id": string | null,"id": string,"name": string,"updated_at": string | null,"uploaded_at": string | null,"uploaded_by": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "created_at"?: string | null,"deleted_at"?: string | null,"deleted_by"?: string | null,"description"?: string | null,"file_path": string,"file_size": number,"file_type": string,"folder_id"?: string | null,"id"?: string,"name": string,"updated_at"?: string | null,"uploaded_at"?: string | null,"uploaded_by"?: string | null
                  }
                  Update: {
                    "created_at"?: string | null,"deleted_at"?: string | null,"deleted_by"?: string | null,"description"?: string | null,"file_path"?: string,"file_size"?: number,"file_type"?: string,"folder_id"?: string | null,"id"?: string,"name"?: string,"updated_at"?: string | null,"uploaded_at"?: string | null,"uploaded_by"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "documents_folder_id_fkey"
      columns: ["folder_id"]
isOneToOne: false
      referencedRelation: "folders"
      referencedColumns: ["id"]
    }
                  ]
                },"folder_areas": {
                  Row: {
                    "area_id": string,"folder_id": string
                  }
                  ComputedFields: never
                  Insert: {
                    "area_id": string,"folder_id": string
                  }
                  Update: {
                    "area_id"?: string,"folder_id"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "folder_areas_area_id_fkey"
      columns: ["area_id"]
isOneToOne: false
      referencedRelation: "areas"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "folder_areas_folder_id_fkey"
      columns: ["folder_id"]
isOneToOne: false
      referencedRelation: "folders"
      referencedColumns: ["id"]
    }
                  ]
                },"folders": {
                  Row: {
                    "created_by": string | null,"folder_name": string,"id": string,"parent_id": string | null
                  }
                  ComputedFields: never
                  Insert: {
                    "created_by"?: string | null,"folder_name": string,"id"?: string,"parent_id"?: string | null
                  }
                  Update: {
                    "created_by"?: string | null,"folder_name"?: string,"id"?: string,"parent_id"?: string | null
                  }
                  Relationships: [
                    {
      foreignKeyName: "folders_parent_id_fkey"
      columns: ["parent_id"]
isOneToOne: false
      referencedRelation: "folders"
      referencedColumns: ["id"]
    }
                  ]
                },"profiles": {
                  Row: {
                    "activated_at": string | null,"apellido_materno": string | null,"apellido_paterno": string | null,"area_id": string | null,"created_at": string,"created_by": string | null,"id": string,"nombre": string | null,"role": Database["public"]['Enums']["app_role"],"updated_at": string
                  }
                  ComputedFields: never
                  Insert: {
                    "activated_at"?: string | null,"apellido_materno"?: string | null,"apellido_paterno"?: string | null,"area_id"?: string | null,"created_at"?: string,"created_by"?: string | null,"id": string,"nombre"?: string | null,"role"?: Database["public"]['Enums']["app_role"],"updated_at"?: string
                  }
                  Update: {
                    "activated_at"?: string | null,"apellido_materno"?: string | null,"apellido_paterno"?: string | null,"area_id"?: string | null,"created_at"?: string,"created_by"?: string | null,"id"?: string,"nombre"?: string | null,"role"?: Database["public"]['Enums']["app_role"],"updated_at"?: string
                  }
                  Relationships: [
                    {
      foreignKeyName: "profiles_area_id_fkey"
      columns: ["area_id"]
isOneToOne: false
      referencedRelation: "areas"
      referencedColumns: ["id"]
    },{
      foreignKeyName: "profiles_created_by_fkey"
      columns: ["created_by"]
isOneToOne: false
      referencedRelation: "profiles"
      referencedColumns: ["id"]
    }
                  ]
                }
          }
          Views: {
            [_ in never]: never
          }
          Functions: {
            "access_document":
{ Args: { "p_access_type": string,"p_document_id": string }; Returns: {
              "file_path": string,"file_type": string,"name": string
            }[]
                           },
"can_access_documents":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"can_download_documents":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"edit_user_data":
{ Args: { "p_apellido_materno": string,"p_apellido_paterno": string,"p_area_id": string,"p_nombre": string,"p_user_id": string }; Returns: undefined
                           },
"email_has_account":
{ Args: { "p_email": string }; Returns: boolean
                           },
"get_all_users":
{ Args: Record<PropertyKey, never>; Returns: {
              "activated_at": string,"apellido_materno": string,"apellido_paterno": string,"area_id": string,"area_name": string,"created_at": string,"email": string,"id": string,"nombre": string,"role": Database["public"]['Enums']["app_role"]
            }[]
                           },
"get_documents_by_ids":
{ Args: { "p_document_ids": (string)[] }; Returns: Json
                           },
"get_folder_documents":
{ Args: { "p_folder_id": string }; Returns: Json
                           },
"has_full_document_access":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"is_admin":
{ Args: Record<PropertyKey, never>; Returns: boolean
                           },
"remove_user":
{ Args: { "p_user_id": string }; Returns: undefined
                           },
"restore_document":
{ Args: { "p_document_id": string }; Returns: undefined
                           },
"soft_delete_document":
{ Args: { "p_document_id": string }; Returns: undefined
                           },
"update_document":
{ Args: { "p_area_ids": (string)[],"p_document_id": string,"p_folder_id": string,"p_name": string }; Returns: undefined
                           },
"update_folder":
{ Args: { "p_area_ids": (string)[],"p_folder_id": string,"p_folder_name": string,"p_parent_id": string }; Returns: undefined
                           }
          }
          Enums: {
            "app_role": "user"|"admin"|"superadmin"
          }
          CompositeTypes: {
            [_ in never]: never
          }
        }
}

type DatabaseWithoutInternals = Omit<Database, '__InternalSupabase'>

type DefaultSchema = DatabaseWithoutInternals[Extract<keyof Database, "public">]

export type Tables<
  DefaultSchemaTableNameOrOptions extends
    | keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
        DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? (DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"] &
      DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Views"])[TableName] extends {
      Row: infer R
    }
    ? R
    : never
  : DefaultSchemaTableNameOrOptions extends keyof (DefaultSchema["Tables"] & DefaultSchema["Views"])
  ? (DefaultSchema["Tables"] & DefaultSchema["Views"])[DefaultSchemaTableNameOrOptions] extends {
      Row: infer R
    }
    ? R
    : never
  : never

export type TablesInsert<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Insert: infer I
    }
    ? I
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Insert: infer I
    }
    ? I
    : never
  : never

export type TablesUpdate<
  DefaultSchemaTableNameOrOptions extends
    | keyof DefaultSchema["Tables"]
    | { schema: keyof DatabaseWithoutInternals },
  TableName extends DefaultSchemaTableNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"]
    : never = never
> = DefaultSchemaTableNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaTableNameOrOptions["schema"]]["Tables"][TableName] extends {
      Update: infer U
    }
    ? U
    : never
  : DefaultSchemaTableNameOrOptions extends keyof DefaultSchema["Tables"]
  ? DefaultSchema["Tables"][DefaultSchemaTableNameOrOptions] extends {
      Update: infer U
    }
    ? U
    : never
  : never

export type Enums<
  DefaultSchemaEnumNameOrOptions extends
    | keyof DefaultSchema["Enums"]
    | { schema: keyof DatabaseWithoutInternals },
  EnumName extends DefaultSchemaEnumNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"]
    : never = never
> = DefaultSchemaEnumNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[DefaultSchemaEnumNameOrOptions["schema"]]["Enums"][EnumName]
  : DefaultSchemaEnumNameOrOptions extends keyof DefaultSchema["Enums"]
  ? DefaultSchema["Enums"][DefaultSchemaEnumNameOrOptions]
  : never

export type CompositeTypes<
  PublicCompositeTypeNameOrOptions extends
    | keyof DefaultSchema["CompositeTypes"]
    | { schema: keyof DatabaseWithoutInternals },
  CompositeTypeName extends PublicCompositeTypeNameOrOptions extends {
    schema: keyof DatabaseWithoutInternals
  }
    ? keyof DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"]
    : never = never
> = PublicCompositeTypeNameOrOptions extends { schema: keyof DatabaseWithoutInternals }
  ? DatabaseWithoutInternals[PublicCompositeTypeNameOrOptions["schema"]]["CompositeTypes"][CompositeTypeName]
  : PublicCompositeTypeNameOrOptions extends keyof DefaultSchema["CompositeTypes"]
  ? DefaultSchema["CompositeTypes"][PublicCompositeTypeNameOrOptions]
  : never

export const Constants = {
  "graphql_public": {
          Enums: {
            
          }
        },"public": {
          Enums: {
            "app_role": ["user", "admin", "superadmin"]
          }
        }
} as const
