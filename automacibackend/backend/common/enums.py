from enum import Enum
from enum import IntEnum as SourceIntEnum
from typing import Type


class _EnumBase:
    @classmethod
    def get_member_keys(cls: Type[Enum]) -> list[str]:
        return [name for name in cls.__members__.keys()]

    @classmethod
    def get_member_values(cls: Type[Enum]) -> list:
        return [item.value for item in cls.__members__.values()]


class IntEnum(_EnumBase, SourceIntEnum):
    """Integer Enum"""

    pass


class StrEnum(_EnumBase, str, Enum):
    """String Enum"""

    pass



class LoginLogStatusType(IntEnum):
    """Login Log Status"""

    fail = 0
    success = 1



class StatusType(IntEnum):
    """Status Type"""

    disable = 0
    enable = 1


class MethodType(StrEnum):
    """Request method"""

    GET = 'GET'
    POST = 'POST'
    PUT = 'PUT'
    DELETE = 'DELETE'
    PATCH = 'PATCH'
    OPTIONS = 'OPTIONS'


class OperaLogCipherType(IntEnum):
    """Operation log encryption type"""

    aes = 0
    md5 = 1
    itsdangerous = 2
    plan = 3

class RoleDataScopeType(IntEnum):
    """Data range"""

    all = 1
    custom = 2


class Role(Enum):
    """Rôles applicatifs. `user` est le rôle par défaut de tout nouveau compte,
    `admin` ouvre le back-office. AgentSys ajoute ici les rôles du cahier des
    charges (valeurs en snake_case, sans accent)."""

    USER = "user"
    ADMIN = "admin"
    COLLABORATOR = "collaborator"
    GARAGE = "garage"


class Secure_token_type(Enum):
    RESET_PWD = "reset_pwd"
    VERIFY_ACCOUNT = "verif_account"
    UPDATE_EMAIL = "update_email"


# --- Domaine AutomaCI -------------------------------------------------------
# Un StrEnum par liste de valeurs fermée du cahier des charges (statuts, types).
# Les valeurs sont celles stockées en base ET échangées avec les clients :
# minuscules, snake_case, sans accent. Exemple :
#
# class OrderStatus(StrEnum):
#     PENDING = 'pending'
#     DELIVERED = 'delivered'


class FuelType(StrEnum):
    ESSENCE = 'essence'
    DIESEL = 'diesel'
    HYBRIDE = 'hybride'
    ELECTRIQUE = 'electrique'


class Transmission(StrEnum):
    AUTOMATIQUE = 'automatique'
    MANUELLE = 'manuelle'


class VehicleOrigin(StrEnum):
    LOCAL = 'local'
    IMPORTE = 'importe'


class VehicleStatus(StrEnum):
    BROUILLON = 'brouillon'
    SOUMIS = 'soumis'
    COMPLET = 'complet'
    PUBLIE = 'publie'
    REJETE = 'rejete'
    VENDU = 'vendu'


class VehicleDocumentKind(StrEnum):
    CARTE_GRISE = 'carte_grise'
    DOUANE = 'douane'
    VISITE_TECHNIQUE = 'visite_technique'
    ASSURANCE = 'assurance'
    VIN_PHOTO = 'vin_photo'
    CNI_PROPRIETAIRE = 'cni_proprietaire'
    MANDAT = 'mandat'


class CollaboratorKind(StrEnum):
    INDEPENDANT = 'independant'
    PARC = 'parc'


class KycStatus(StrEnum):
    EN_ATTENTE = 'en_attente'
    APPROUVE = 'approuve'
    REJETE = 'rejete'


class KycDocumentKind(StrEnum):
    PIECE_IDENTITE = 'piece_identite'
    SELFIE = 'selfie'
    RCCM = 'rccm'
    DFE = 'dfe'


class TestDriveKind(StrEnum):
    ESSAI = 'essai'
    VIDEO_WHATSAPP = 'video_whatsapp'


class TestDriveStatus(StrEnum):
    DEMANDE = 'demande'
    CONFIRME = 'confirme'
    EFFECTUE = 'effectue'
    ANNULE = 'annule'


class InspectionStatus(StrEnum):
    COMMANDEE = 'commandee'
    PAYEE = 'payee'
    ASSIGNEE = 'assignee'
    EN_COURS = 'en_cours'
    RAPPORT_DEPOSE = 'rapport_depose'
    CERTIFIEE = 'certifiee'
    ANNULEE = 'annulee'


class PointResult(StrEnum):
    OK = 'ok'
    A_SURVEILLER = 'a_surveiller'
    DEFAUT = 'defaut'
    NON_VERIFIE = 'non_verifie'


class SaleStatus(StrEnum):
    OUVERTE = 'ouverte'
    CONCLUE = 'conclue'
    ANNULEE = 'annulee'


class PaymentMethod(StrEnum):
    VIREMENT = 'virement'
    CHEQUE_BANQUE = 'cheque_banque'
    SEQUESTRE = 'sequestre'


class CommissionStatus(StrEnum):
    ESTIMEE = 'estimee'
    VALIDEE = 'validee'
    PAYEE = 'payee'
