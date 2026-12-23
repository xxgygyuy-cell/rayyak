export type Profile = {
 id:string; display_name:string|null; avatar_path:string|null;
 role:'user'|'moderator'|'admin'; status:'active'|'banned'|'suspended';
}
export type Product = {id:string;name:string;brand:string|null;slug:string;description:string|null;status:string;category_id:string|null}
export type Category = {id:string;name_ar:string;slug:string;is_active:boolean}
